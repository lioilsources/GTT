import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:vector_math/vector_math.dart' as vm;

import '../surface.dart';
import '../surface_core.dart';
import '../view3d.dart';
import 'mesh3.dart';
import 'scene3d.dart' show GroundStack, bridgeSlots, groundSlots, shadowSlot;

/// The 3D views of client F (specs/camera.md v2 "Klient F (3D)"): Flutter GPU draws the world with
/// a depth buffer into a texture that the game draws under the HUD. [World3D.load] returns null
/// where Flutter GPU or the shader bundle is not available (the game then stays top-down).
class World3D {
  World3D._(this._ctx, this._world, this._decal);

  static const shaderBundle = 'packages/world_engine/assets/gpu/world.shaderbundle';

  /// Depth bias per ground layer, a fraction of the distance to the eye (scene3d.dart GroundLayer).
  static const double layerBias = 0.00015;

  static Future<World3D?> load() async {
    try {
      final ctx = gpu.gpuContext;
      final lib = await gpu.ShaderLibrary.fromAsset(shaderBundle);
      if (lib == null) return null;
      final wv = lib['WorldVertex'], wf = lib['WorldFragment'], dv = lib['DecalVertex'], df = lib['DecalFragment'];
      if (wv == null || wf == null || dv == null || df == null) return null;
      return World3D._(ctx, ctx.createRenderPipeline(wv, wf), ctx.createRenderPipeline(dv, df));
    } catch (e) {
      debugPrint('World3D: no Flutter GPU ($e); 3D views off');
      return null;
    }
  }

  final gpu.GpuContext _ctx;
  final gpu.RenderPipeline _world;
  final gpu.RenderPipeline _decal;
  /// Per-frame data: the moving things alone take up to ~2 MB (trees, 3D car shapes).
  static const _hostBlock = 4 * 1024 * 1024;
  late final gpu.HostBuffer _host = _ctx.createHostBuffer(blockLengthInBytes: _hostBlock);
  int _hostUsed = 0;

  /// HostBuffer opens a new block only once the current one is full; data that starts before its end
  /// and reaches over it throws, and the game would lose the 3D views for good. Such data gets a
  /// buffer of its own.
  gpu.BufferView _emplace(ByteData d) {
    final n = d.lengthInBytes, align = _ctx.minimumUniformByteAlignment;
    final at = (_hostUsed + align - 1) ~/ align * align;
    if (at + n > _hostBlock) {
      return gpu.BufferView(_ctx.createDeviceBufferWithCopy(d), offsetInBytes: 0, lengthInBytes: n);
    }
    _hostUsed = at + n;
    return _host.emplace(d);
  }

  gpu.GpuImageSurface? _surface;
  gpu.Texture? _depth;
  gpu.Texture? _msaa;

  /// Uploads a static mesh (a chunk's ground or buildings).
  GpuMesh upload(Mesh3 m) => GpuMesh._(
    _ctx.createDeviceBufferWithCopy(ByteData.sublistView(m.vertices)),
    _ctx.createDeviceBufferWithCopy(ByteData.sublistView(m.indices)),
    m.indexCount,
  );

  /// Uploads a chunk's ground stack (one buffer, drawn slot by slot).
  GpuStack uploadStack(GroundStack st) => GpuStack._(upload(st.mesh), st.start, st.count);

  /// The decal texture of a top-down picture (ground marks); null if it cannot be wrapped.
  gpu.Texture? texture(ui.Image image) {
    try {
      return gpu.Texture.fromImage(_ctx, image);
    } catch (_) {
      return null;
    }
  }

  /// The surface maps of the 3D views (specs/style.md v3) in one texture (R road, G sidewalk,
  /// B roof; a missing map white), with a mip chain where the backend samples hand-built mips;
  /// null without maps or if the texture cannot be made (the surfaces stay plain).
  gpu.Texture? surfaceTexture(SurfaceMaps maps) {
    final n = maps.size;
    if (n < 1 || maps.gray.isEmpty) return null;
    try {
      final rgba = packSurfaceRgba(
        n,
        maps.gray[SurfaceKind.road],
        maps.gray[SurfaceKind.sidewalk],
        maps.gray[SurfaceKind.roof],
      );
      var mips = _ctx.doesSupportManuallyMippedTextures ? mipChainRgba(rgba, n) : [rgba];
      final most = gpu.Texture.fullMipCount(n, n);
      if (mips.length > most) mips = mips.sublist(0, most);
      final tex = _ctx.createTexture(gpu.StorageMode.hostVisible, n, n,
          enableRenderTargetUsage: false, mipLevelCount: mips.length);
      for (var l = 0; l < mips.length; l++) {
        tex.overwrite(ByteData.sublistView(mips[l]), mipLevel: l);
      }
      return tex;
    } catch (e) {
      debugPrint('World3D: no surface texture ($e)');
      return null;
    }
  }

  /// Its own scope: the closure sent to the isolate must not see the picture or the GPU context.
  static Future<List<Uint8List>> _mips(Uint8List base, int w, int h) => Isolate.run(() => _smaller(base, w, h, 3));

  static List<Uint8List> _smaller(Uint8List rgba, int w, int h, int levels) {
    final out = <Uint8List>[];
    var last = rgba;
    for (var l = 0; l < levels; l++) {
      out.add(last = halfRgba(last, w >> l, h >> l));
    }
    return out;
  }

  /// The facade atlas (specs/citylook.md v3) with a few mips: more would blend its strips.
  Future<gpu.Texture?> atlasTexture(ui.Image? img) async {
    if (img == null) return null;
    try {
      final data = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      if (data == null) return null;
      // The smaller levels off the UI isolate: several million pixels.
      final w = img.width, h = img.height;
      final base = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      final mips = [
        base,
        if (_ctx.doesSupportManuallyMippedTextures) ...await _mips(base, w, h),
      ];
      final tex = _ctx.createTexture(gpu.StorageMode.hostVisible, img.width, img.height,
          enableRenderTargetUsage: false, mipLevelCount: mips.length);
      for (var l = 0; l < mips.length; l++) {
        tex.overwrite(ByteData.sublistView(mips[l]), mipLevel: l);
      }
      return tex;
    } catch (e) {
      debugPrint('World3D: no facade atlas ($e)');
      return null;
    }
  }

  bool _msaaOn = false;

  void _ensureTargets(int w, int h, bool wantMsaa) {
    final msaa = wantMsaa && _ctx.doesSupportOffscreenMSAA;
    final s = _surface;
    if (s != null && s.width == w && s.height == h && msaa == _msaaOn) return;
    _msaaOn = msaa;
    _surface = _createSurface(w, h);
    _msaa = msaa
        ? _ctx.createTexture(gpu.StorageMode.deviceTransient, w, h, format: _surface!.format, sampleCount: 4,
            enableShaderReadUsage: false)
        : null;
    _depth = _ctx.createTexture(
      gpu.StorageMode.deviceTransient,
      w,
      h,
      format: _ctx.defaultDepthStencilFormat,
      sampleCount: msaa ? 4 : 1,
      enableShaderReadUsage: false,
    );
  }

  /// An image surface in the context's colour format, else plain 8-bit RGBA / BGRA (a wide-gamut
  /// default is not a surface format).
  gpu.GpuImageSurface _createSurface(int w, int h) {
    Object? err;
    for (final f in [null, gpu.PixelFormat.r8g8b8a8UNormInt, gpu.PixelFormat.b8g8r8a8UNormInt]) {
      try {
        return _ctx.createImageSurface(w, h, format: f);
      } catch (e) {
        err = e;
      }
    }
    throw err!;
  }

  /// Draws one frame into a [pxW] × [pxH] image (clear: transparent, so the sky shows through);
  /// [multisample] = 4× multisampling where the device has it (specs/quality.md).
  ui.Image? draw(Frame3 f, int pxW, int pxH, {bool multisample = true}) {
    _ensureTargets(pxW, pxH, multisample);
    final surface = _surface!;
    final frame = surface.acquireNextFrame();
    final cb = _ctx.createCommandBuffer();
    final msaa = _msaa;
    final color = msaa == null
        ? gpu.ColorAttachment(texture: frame.colorTexture, clearValue: _zero)
        : gpu.ColorAttachment(
            texture: msaa,
            resolveTexture: frame.colorTexture,
            storeAction: gpu.StoreAction.multisampleResolve,
            clearValue: _zero,
          );
    final pass = cb.createRenderPass(
      gpu.RenderTarget.singleColor(
        color,
        depthStencilAttachment: gpu.DepthStencilAttachment(texture: _depth!, depthClearValue: 1.0),
      ),
    );
    final v = f.view;
    final vert = Float32List(20)..setRange(0, 16, v.m);
    vert[16] = v.pose.eye.x;
    vert[17] = v.pose.eye.y;
    vert[18] = v.pose.eye.z;
    vert[19] = layerBias;
    final vu = _emplace(ByteData.sublistView(vert));
    gpu.BufferView fragOf({
      required bool fade,
      double clipR = 0,
      (double, double, double, double)? mask,
      bool fog = true,
    }) {
      final d = Float32List(32);
      d[0] = f.fogColor.r;
      d[1] = f.fogColor.g;
      d[2] = f.fogColor.b;
      d[3] = 1;
      // Far scenery hazes its own colours (specs/models.md v10): the fog never reaches it.
      d[4] = fog ? f.fogStart : _noFogM;
      d[5] = fog ? f.fogEnd : 2 * _noFogM;
      d[6] = clipR;
      d[7] = fade ? 1 : 0;
      d[8] = f.car.x;
      d[9] = f.car.y;
      d[10] = f.car.z;
      d[12] = v.pose.eye.x;
      d[13] = v.pose.eye.y;
      d[14] = v.pose.eye.z;
      final (mx0, my0, mx1, my1) = mask ?? (1.0, 0.0, 0.0, 0.0);
      d[16] = mx0;
      d[17] = my0;
      d[18] = mx1;
      d[19] = my1;
      final sp = f.surfaceParams;
      if (f.surface != null && sp != null) {
        d[20] = sp.kRoad;
        d[21] = sp.kSidewalk;
        d[22] = sp.kRoof;
        d[24] = 1 / sp.tileRoad;
        d[25] = 1 / sp.tileSidewalk;
        d[26] = 1 / sp.tileRoof;
        d[28] = sp.fadeStart;
        d[29] = sp.fadeEnd;
      } else {
        d[29] = 1; // smoothstep(0, 1, ·) with k = 0: no texture
      }
      return _emplace(ByteData.sublistView(d));
    }

    final plain = fragOf(fade: false, clipR: f.clipR);
    final faded = f.fade ? fragOf(fade: true, clipR: f.clipR) : plain;
    final vSlot = _world.vertexShader.getUniformSlot('VertInfo');
    final fSlot = _world.fragmentShader.getUniformSlot('FragInfo');
    final tSlot = _world.fragmentShader.getUniformSlot('facade');
    final sSlot = _world.fragmentShader.getUniformSlot('surface');
    final facade = f.facade;
    // Without surface maps the facade stands in (k = 0, it is never seen).
    final surfTex = f.surface ?? facade;
    final surfaceSampler = gpu.SamplerOptions(
      minFilter: gpu.MinMagFilter.linear,
      magFilter: gpu.MinMagFilter.linear,
      mipFilter: gpu.MipFilter.linear,
      widthAddressMode: gpu.SamplerAddressMode.repeat,
      heightAddressMode: gpu.SamplerAddressMode.repeat,
    );
    final sampler = gpu.SamplerOptions(
      minFilter: gpu.MinMagFilter.linear,
      magFilter: gpu.MinMagFilter.linear,
      widthAddressMode: gpu.SamplerAddressMode.repeat,
      heightAddressMode: gpu.SamplerAddressMode.repeat,
    );

    void setup({bool write = true, bool depthOnly = false, bool strict = false}) {
      // Bindings persist across draws: a texture bound for another shader would stay bound.
      pass.clearBindings();
      pass.bindPipeline(_world);
      pass.setDepthWriteEnable(write);
      pass.setDepthCompareOperation(strict ? gpu.CompareFunction.less : gpu.CompareFunction.lessEqual);
      pass.setCullMode(gpu.CullMode.none);
      pass.setColorBlendEnable(true);
      pass.setColorBlendEquation(depthOnly ? _keepColor : gpu.ColorBlendEquation());
    }

    void drawMesh(
      gpu.BufferView vb,
      gpu.BufferView ib,
      int count,
      gpu.BufferView frag, {
      bool write = true,
      bool depthOnly = false,
      bool strict = false,
      gpu.Texture? texture,
      bool mipped = false,
    }) {
      if (count == 0) return;
      setup(write: write, depthOnly: depthOnly, strict: strict);
      pass.bindVertexBuffer(vb);
      pass.bindIndexBuffer(ib, gpu.IndexType.int32);
      pass.bindUniform(vSlot, vu);
      pass.bindUniform(fSlot, frag);
      pass.bindTexture(tSlot, texture ?? facade, sampler: mipped ? surfaceSampler : sampler);
      pass.bindTexture(sSlot, surfTex, sampler: surfaceSampler);
      pass.drawIndexed(count);
    }

    void drawStatic(GpuMesh m, gpu.BufferView frag, {bool depthOnly = false}) =>
        drawMesh(m._vView, m._iView, m.count, frag, depthOnly: depthOnly);

    void drawDynamic(Mesh3 m, gpu.BufferView frag) {
      if (m.isEmpty) return;
      drawMesh(
        _emplace(ByteData.sublistView(m.vertices)),
        _emplace(ByteData.sublistView(m.indices)),
        m.indexCount,
        frag,
      );
    }

    var calls = 0, tris = 0;
    for (final m in f.ground) {
      drawStatic(m, plain);
      calls++;
      tris += m.count ~/ 3;
    }
    // A stack in paint order, slot by slot across the chunks, on the depth so far without
    // writing it (the top view's order wins over small height differences). The cast shadows of
    // the ground stack write depth with a strict test: a pixel already shaded is not shaded again
    // (specs/style.md v2, shadows do not add up).
    void drawStacks(List<GpuStack> stacks, int slots, {int strictSlot = -1}) {
      for (var slot = 0; slot < slots; slot++) {
        for (final st in stacks) {
          final n = st.count[slot];
          if (n == 0) continue;
          final ib = st.mesh._iView;
          drawMesh(
            st.mesh._vView,
            gpu.BufferView(ib.buffer, offsetInBytes: st.start[slot] * 4, lengthInBytes: n * 4),
            n,
            plain,
            write: slot == strictSlot,
            strict: slot == strictSlot,
          );
          calls++;
          tris += n ~/ 3;
        }
      }
    }

    drawStacks(f.stacks, groundSlots, strictSlot: shadowSlot);
    // Then the depth of the ground (colour kept): walls reach 1.5 m below their foot to meet the sunk
    // terrain, and without it that part showed in front of the road, so cars before it seemed to fly.
    for (final st in f.stacks) {
      drawStatic(st.mesh, plain, depthOnly: true);
      calls++;
    }
    for (final m in f.buildings) {
      drawMesh(m._vView, m._iView, m.count, faded, texture: m.atlas ? f.walls : null, mipped: m.atlas);
      calls++;
      tris += m.count ~/ 3;
    }
    // Landmark models (specs/models.md): with depth like buildings, each mesh with its texture.
    for (final m in f.models) {
      drawMesh(m.mesh._vView, m.mesh._iView, m.mesh.count, faded, texture: m.texture);
      calls++;
      tris += m.mesh.count ~/ 3;
    }
    final ringFrag = f.ring.isEmpty ? plain : fragOf(fade: false, mask: f.ringMask);
    for (final m in f.ring) {
      drawStatic(m, ringFrag);
      calls++;
      tris += m.count ~/ 3;
    }
    // Bridges: painted in pass order over what is drawn so far, then their depth is written
    // (colour kept) so cars and trees under them stay hidden; then the deck skirts.
    drawStacks(f.bridges, bridgeSlots);
    for (final st in f.bridges) {
      drawStatic(st.mesh, plain, depthOnly: true);
      calls++;
    }
    for (final m in f.skirts) {
      drawStatic(m, plain);
      calls++;
      tris += m.count ~/ 3;
    }
    drawDynamic(f.trees, faded);
    drawDynamic(f.dynamic, plain);
    calls += 2;
    tris += (f.trees.indexCount + f.dynamic.indexCount) ~/ 3;
    // Far scenery (silhouettes, cable cars): pulled in past the fog end, without the scene fog,
    // with depth like buildings.
    final far = f.far;
    if (far != null && !far.isEmpty) {
      drawDynamic(far, fragOf(fade: false, fog: false));
      calls++;
      tris += far.indexCount ~/ 3;
    }
    // Ground marks: the top-down texture over the ground, depth tested, not written.
    final decal = f.decal;
    if (decal != null && decal.indices.isNotEmpty) {
      pass.clearBindings();
      pass.bindPipeline(_decal);
      pass.setDepthWriteEnable(false);
      pass.setDepthCompareOperation(gpu.CompareFunction.lessEqual);
      pass.setCullMode(gpu.CullMode.none);
      pass.setColorBlendEnable(true);
      pass.setColorBlendEquation(gpu.ColorBlendEquation());
      final dvert = Float32List(20)..setRange(0, 16, v.m);
      dvert[16] = v.pose.eye.x;
      dvert[17] = v.pose.eye.y;
      dvert[18] = v.pose.eye.z;
      dvert[19] = 13.5 * layerBias;
      pass.bindVertexBuffer(_emplace(ByteData.sublistView(decal.mesh)));
      pass.bindIndexBuffer(_emplace(ByteData.sublistView(decal.indices)), gpu.IndexType.int32);
      pass.bindUniform(_decal.vertexShader.getUniformSlot('VertInfo'), _emplace(ByteData.sublistView(dvert)));
      pass.bindTexture(
        _decal.fragmentShader.getUniformSlot('marks'),
        decal.texture,
        sampler: gpu.SamplerOptions(minFilter: gpu.MinMagFilter.linear, magFilter: gpu.MinMagFilter.linear),
      );
      pass.drawIndexed(decal.indices.length);
      calls++;
    }
    frame.present(cb);
    cb.submit();
    _host.reset();
    _hostUsed = 0;
    stats
      ..drawCalls = calls
      ..triangles = tris;
    return surface.currentImage;
  }

  final stats = Stats3();

  /// Fog start of a draw without the scene fog (m): far beyond any view.
  static const double _noFogM = 1e7;
  static final _zero = vm.Vector4.zero();

  /// Blending that keeps the colour: a draw that only writes depth.
  static final _keepColor = gpu.ColorBlendEquation(
    sourceColorBlendFactor: gpu.BlendFactor.zero,
    destinationColorBlendFactor: gpu.BlendFactor.one,
    sourceAlphaBlendFactor: gpu.BlendFactor.zero,
    destinationAlphaBlendFactor: gpu.BlendFactor.one,
  );
}

class Stats3 {
  int drawCalls = 0;
  int triangles = 0;
}

/// A static mesh on the GPU.
class GpuMesh {
  GpuMesh._(gpu.DeviceBuffer v, gpu.DeviceBuffer i, this.count)
    : _vView = gpu.BufferView(v, offsetInBytes: 0, lengthInBytes: v.sizeInBytes),
      _iView = gpu.BufferView(i, offsetInBytes: 0, lengthInBytes: i.sizeInBytes);
  final gpu.BufferView _vView;
  final gpu.BufferView _iView;
  final int count;

  /// Built for the painted facade atlas (Frame3.walls), not the window texture.
  bool atlas = false;
}

/// A landmark model mesh and its texture (null = the frame's facade texture).
typedef ModelDraw3 = ({GpuMesh mesh, gpu.Texture? texture});

/// A chunk's ground stack on the GPU.
class GpuStack {
  GpuStack._(this.mesh, this.start, this.count);
  final GpuMesh mesh;
  final List<int> start;
  final List<int> count;
}

/// The ground marks texture and its draped grid (x, y, z, u, v per vertex).
class Decal3 {
  Decal3(this.texture, this.mesh, this.indices);
  final gpu.Texture texture;
  final Float32List mesh;
  final Uint32List indices;
}

/// Everything one 3D frame draws.
class Frame3 {
  Frame3({
    required this.view,
    required this.car,
    required this.facade,
    this.walls,
    required this.fogColor,
    this.fogStart = fogStartM,
    this.fogEnd = fogEndM,
    this.clipR = 0,
    this.fade = false,
    this.ground = const [],
    this.stacks = const [],
    this.bridges = const [],
    this.skirts = const [],
    this.buildings = const [],
    this.models = const [],
    this.ring = const [],
    this.ringMask,
    required this.trees,
    required this.dynamic,
    this.decal,
    this.surface,
    this.surfaceParams,
    this.far,
  });

  final View3 view;
  final P3 car;

  /// The facade texture (day or night, textures.dart): windows on walls, white elsewhere.
  final gpu.Texture facade;

  /// The painted facade atlas of the [buildings] built for it (GpuMesh.atlas); null = none.
  final gpu.Texture? walls;
  final ui.Color fogColor;
  final double fogStart;
  final double fogEnd;
  final double clipR;
  final bool fade;
  /// Terrain (with depth), then the ground stacks (painter order), then bridges (with depth).
  final List<GpuMesh> ground;
  final List<GpuStack> stacks;
  final List<GpuStack> bridges;
  final List<GpuMesh> skirts;
  final List<GpuMesh> buildings;

  /// Landmark model meshes and their textures (null = [facade]).
  final List<ModelDraw3> models;
  final List<GpuMesh> ring;

  /// The rectangle drawn near (x0, y0, x1, y1): the ring is not drawn there.
  final (double, double, double, double)? ringMask;
  final Mesh3 trees;
  final Mesh3 dynamic;

  /// Far scenery (FarScenery): drawn without the scene fog; null = none.
  final Mesh3? far;
  final Decal3? decal;

  /// Surface maps (World3D.surfaceTexture) and their strengths; null = plain surfaces.
  final gpu.Texture? surface;
  final SurfaceParams3? surfaceParams;
}

/// Strength k (0 = off), tile (m) per surface kind and the fade with the distance from the eye
/// (specs/style.md v3 "Filtrace a LOD").
class SurfaceParams3 {
  const SurfaceParams3({
    required this.kRoad,
    required this.kSidewalk,
    required this.kRoof,
    required this.tileRoad,
    required this.tileSidewalk,
    required this.tileRoof,
    required this.fadeStart,
    required this.fadeEnd,
  });

  final double kRoad, kSidewalk, kRoof;
  final double tileRoad, tileSidewalk, tileRoof;
  final double fadeStart, fadeEnd;
}
