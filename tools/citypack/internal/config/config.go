// Package config loads city.yaml, tuning.yaml, landmarks.yaml and spots.yaml.
package config

import (
	"encoding/json"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"

	"gopkg.in/yaml.v3"
)

type LatLon struct {
	Lat float64 `yaml:"lat"`
	Lon float64 `yaml:"lon"`
}

type City struct {
	ID              string `yaml:"id"`
	Name            string `yaml:"name"`
	Origin          LatLon `yaml:"origin"`
	DriveSide       string `yaml:"drive_side"`
	Units           string `yaml:"units"`
	Area            string `yaml:"area"`
	OvertureRelease string `yaml:"overture_release"`
	// HeightSources: building height sources in order of preference. `overture` (height, then
	// num_floors) is always first; `ghsl` fills buildings without either from GHS-BUILT-H
	// (docs/citypack.md); default_height_m covers the rest.
	HeightSources   []string `yaml:"height_sources"`
	RoadKeepClasses []string `yaml:"road_keep_classes"`
	RoadKeepNames   []string `yaml:"road_keep_names"`
	NameLangs       []string `yaml:"name_langs"` // e.g. [en, ja-Latn]: Overture names.common first, Latin-script primary last
	// NameBlock: Go regexps, matched case-insensitively anywhere in a display name; a matching
	// street, water or park name is left out of the pack (the feature is unnamed). Tehran:
	// political figures and events (plans/M18_TEHERAN.md X7, docs/citypack.md).
	NameBlock []string       `yaml:"name_block"`
	nameBlock *regexp.Regexp `yaml:"-"`
	// NameReplace: another display name for a street, water or park, checked before name_block.
	// Tehran: some hidden streets show their documented neutral pre-1979 name (docs/citypack.md).
	NameReplace    []NameReplace `yaml:"name_replace"`
	Style          string        `yaml:"style"`
	Start          Start         `yaml:"start"`
	DefaultHeightM float64       `yaml:"default_height_m"`
	MaxChunkKB     int           `yaml:"max_chunk_kb"`
	DistrictsFile  string        `yaml:"districts"`
	// Terrain (specs/terrain.md): sources in order of preference; `local` reads
	// content/cities/<id>/dem/*.asc, `terrain_tiles` AWS Terrain Tiles. Empty = no elevation.
	ElevationSources     []string `yaml:"elevation_sources"`
	ElevationIsBareEarth *bool    `yaml:"elevation_is_bare_earth"`
	// TerrainExaggeration overrides tuning terrain.exaggeration for this city (0 = tuning); the
	// manifest carries the value, so clients need nothing (Hong Kong: 550 m hills, specs/terrain.md).
	TerrainExaggeration float64 `yaml:"terrain_exaggeration"`
	// Nature (specs/nature.md).
	TreeInventory    *TreeInventory    `yaml:"tree_inventory"`
	WaterClassByName map[string]string `yaml:"water_class_by_name"`
	// SeaFromLand: the open sea is the area minus Overture's coastline land polygons (land/islet),
	// for cities whose straits and seas are not water polygons (Istanbul: Bosphorus, Golden Horn,
	// Marmara are only labels, `physical`). Sea pieces take the name of the nearest named feature.
	SeaFromLand bool `yaml:"sea_from_land"`
	// WaterLabels name sea or bay water that has no label nearby in the fetched data (Rio: the
	// Atlantic off Copacabana and Ipanema; Overture's label lies far offshore, outside the bbox).
	WaterLabels []WaterLabel       `yaml:"water_labels"`
	WaterLevelM map[string]float64 `yaml:"water_level_m"` // real water level by name, over the bank estimate (tidal rivers in a surface model)
	// ValidateTerrain loosens validate's terrain tolerances (tuning.yaml terrain.pipeline) for this
	// city only; a value below the tuning one is ignored (Istanbul's steep lanes, docs/citypack.md).
	ValidateTerrain *ValidateTerrain `yaml:"validate_terrain"`
	Dir             string           `yaml:"-"`
	AreaRing        [][2]float64     `yaml:"-"` // lon, lat; with arteries on: the frame
	CoreRing        [][2]float64     `yaml:"-"` // the area.geojson ring
	Arteries        *Arteries        `yaml:"-"` // nil without -arteries
	// DetailWKT is the full-detail area (centre + corridors, WGS84) once the detail step ran.
	DetailWKT string `yaml:"-"`
}

// WaterLabel is a hand-placed name point for unnamed sea pieces (nature step, like a `physical` bay label).
type WaterLabel struct {
	Name   string `yaml:"name"`
	LatLon `yaml:",inline"`
}

// TreeInventory is a city tree census read as CSV (specs/nature.md, trees step 1).
// Least tolerances of `validate` in a city with arteries (specs/citypack.md "Tepny").
const (
	arteriesStripMaxM = 15.0
	arteriesLowDeck   = 20
)

// ValidateTerrain holds per-city terrain tolerances of `validate` (0 = the tuning value).
type ValidateTerrain struct {
	RoadGapShare   float64 `yaml:"road_gap_share"`
	RoadStripShare float64 `yaml:"road_strip_share"`
	RoadStripMaxM  float64 `yaml:"road_strip_max_m"`
	TrenchShare    float64 `yaml:"trench_share"`
	ParallelShare  float64 `yaml:"parallel_share"`
	// LowDeckSamples: bridge samples allowed under terrain.pipeline.bridge_min_clear_m over a road
	// (Hong Kong: Overture stacks Mid-Levels flyovers and their slip roads at one level).
	LowDeckSamples int `yaml:"low_deck_samples"`
}

type TreeInventory struct {
	URL         string  `yaml:"url"` // Socrata-style CSV endpoint; the area bbox is appended to $where
	Where       string  `yaml:"where"`
	Lat         string  `yaml:"lat"`
	Lon         string  `yaml:"lon"`
	DBH         string  `yaml:"dbh"`       // trunk diameter column
	DBHToCM     float64 `yaml:"dbh_to_cm"` // unit factor (inches: 2.54)
	Attribution string  `yaml:"attribution"`
	Licence     string  `yaml:"licence"`
}

// BareEarth reports whether the DEM is a terrain model (default) rather than a surface model.
// checkHeightSources allows [overture] and [overture, ghsl] (empty = [overture]).
func (c *City) checkHeightSources() error {
	ok := len(c.HeightSources) == 0 || slices.Equal(c.HeightSources, []string{"overture"}) ||
		slices.Equal(c.HeightSources, []string{"overture", "ghsl"})
	if !ok {
		return fmt.Errorf("city.yaml: height_sources %v: want [overture] or [overture, ghsl]", c.HeightSources)
	}
	return nil
}

// UsesGHSL reports whether building heights fall back to GHSL.
func (c *City) UsesGHSL() bool { return slices.Contains(c.HeightSources, "ghsl") }

func (c *City) BareEarth() bool { return c.ElevationIsBareEarth == nil || *c.ElevationIsBareEarth }

type Start struct {
	LatLon     `yaml:",inline"`
	HeadingDeg float64 `yaml:"heading_deg"` // compass: 0 = north, 90 = east
	Street     string  `yaml:"street"`      // snap only onto edges with this name
}

// Tuning is the part of content/tuning.yaml the pipeline uses. Every field is required.
type Tuning struct {
	CarScale       float64 `yaml:"car_scale"`
	LaneWidthM     float64 `yaml:"lane_width_m"`
	SidewalkWidthM float64 `yaml:"sidewalk_width_m"`
	ChunkM         int     `yaml:"chunk_m"`
	Roads          struct {
		LanesByClass        map[string]int `yaml:"lanes_by_class"`
		LinkLanes           int            `yaml:"link_lanes"`
		MinKeptLanes        int            `yaml:"min_kept_lanes"`
		OnewayLaneReduction int            `yaml:"oneway_lane_reduction"`
		AlleyWidthLanes     float64        `yaml:"alley_width_lanes"`
	} `yaml:"roads"`
	Buildings struct {
		SimplifyM       float64   `yaml:"simplify_m"`
		MergeGapM       float64   `yaml:"merge_gap_m"`
		HeightBandsM    []float64 `yaml:"height_bands_m"`
		MinAreaM2       float64   `yaml:"min_area_m2"`
		FloorHeightM    float64   `yaml:"floor_height_m"`
		LandmarkSearchM float64   `yaml:"landmark_search_m"`
		DegenerateM2    float64   `yaml:"degenerate_m2"`
		GHSLMinM        float64   `yaml:"ghsl_min_m"`
		GHSLMaxM        float64   `yaml:"ghsl_max_m"`
	} `yaml:"buildings"`
	Ground struct {
		SimplifyM float64 `yaml:"simplify_m"`
		MinAreaM2 float64 `yaml:"min_area_m2"`
	} `yaml:"ground"`
	Zones struct {
		StreetWidthM float64 `yaml:"street_width_m"`
		GapMarginM   float64 `yaml:"gap_margin_m"`
		MinBarrierM  float64 `yaml:"min_barrier_m"`
	} `yaml:"zones"`
	Trams struct {
		MinTrackM     float64 `yaml:"min_track_m"`
		StopSpacingM  float64 `yaml:"stop_spacing_m"`
		StopMinChainM float64 `yaml:"stop_min_chain_m"`
	} `yaml:"trams"`
	Terrain TerrainTuning `yaml:"terrain"`
	Nature  NatureTuning  `yaml:"nature"`
	Flow    struct {
		GapCloseM float64 `yaml:"gap_close_m"`
	} `yaml:"flow"`
	Models ModelsTuning `yaml:"models"`
	Route  struct {
		ClassCost []int `yaml:"class_cost"`
	} `yaml:"route"`
	Race RaceTuning `yaml:"race"`
}

// RaceTuning is tuning.yaml `race`, the keys of track building (specs/citypack.md v8 "Tratě").
type RaceTuning struct {
	StageM      float64              `yaml:"stage_m"`
	TargetM     float64              `yaml:"target_m"`
	LapsMax     int                  `yaml:"laps_max"`
	LenM        map[string][]float64 `yaml:"len_m"`
	ViaSearchM  float64              `yaml:"via_search_m"`
	CpEveryM    float64              `yaml:"cp_every_m"`
	CpTurnRad   float64              `yaml:"cp_turn_rad"`
	CpRadiusM   float64              `yaml:"cp_radius_m"`
	GridLenM    float64              `yaml:"grid_len_m"`
	GridRowM    float64              `yaml:"grid_row_m"`
	GridWidthM  float64              `yaml:"grid_width_m"`
	GridTurnRad float64              `yaml:"grid_turn_rad"`
	TurnMaxRad  float64              `yaml:"turn_max_rad"`
}

// ModelsTuning is tuning.yaml `models` (specs/models.md).
type ModelsTuning struct {
	Enabled          bool    `yaml:"enabled"`
	MaxTris          int     `yaml:"max_tris"`
	MaxTrisException int     `yaml:"max_tris_exception"`
	CityMaxTris      int     `yaml:"city_max_tris"`
	CityMaxBytes     int     `yaml:"city_max_bytes"`
	MinDetailM       float64 `yaml:"min_detail_m"`
	MaxDetailM       float64 `yaml:"max_detail_m"`
	DetailStepM      float64 `yaml:"detail_step_m"`
	NearM            float64 `yaml:"near_m"`
	HysteresisM      float64 `yaml:"hysteresis_m"`
	MaxFull          int     `yaml:"max_full"`
	RoofPlanMaxPolys int     `yaml:"roof_plan_max_polys"`
	WeldM            float64 `yaml:"weld_m"`
	PlanSimplifyM    float64 `yaml:"plan_simplify_m"`
	ReplaceShare     float64 `yaml:"replace_share"`
	FootTolM         float64 `yaml:"foot_tolerance_m"`
	MaxOffsetM       float64 `yaml:"max_offset_m"`
	CopperMinTopM    float64 `yaml:"copper_min_top_m"` // v2: slender tall parts get copper roofs
	CopperSlender    float64 `yaml:"copper_slender"`
	BridgeEndM       float64 `yaml:"bridge_end_m"`     // v3: deck this close to either end sits on the terrain
	BridgeClearM     float64 `yaml:"bridge_clear_m"`   // v3 validate: no bridge face from a road up to this
	BridgeBelowM     float64 `yaml:"bridge_below_m"`   // v3 validate: … nor this close below it (depth fight)
	GroundFloatM     float64 `yaml:"ground_float_m"`   // v4: ground this high above the lowest is an underside
	PartBoxSlackM    float64 `yaml:"part_box_slack_m"` // v4: models.yaml `parts` box slack for other groups
	Silhouette       struct {
		MassifStepM float64 `yaml:"massif_step_m"` // v10: massif grid step
		MaxTris     int     `yaml:"max_tris"`      // v10 validate: statue triangles
	} `yaml:"silhouette"`
	Cableway struct {
		SagFrac      float64 `yaml:"sag_frac"`       // v10 validate: cable sag / span length
		HangerM      float64 `yaml:"hanger_m"`       // v10 validate: cabin roof below the cable
		CabinHeightM float64 `yaml:"cabin_height_m"` // v10 validate: cabin bottom above the terrain
	} `yaml:"cableway"`
}

// ModelsFile is content/cities/<id>/models.yaml (specs/models.md, METROPOLE_LANDMARKS3D_PLAN 4.3).
type ModelsFile struct {
	Source string                 `yaml:"source"` // ipr_praha_3d | nyc_3d | plateau | overture_parts | manual
	Files  []string               `yaml:"files"`  // source files in run/citypack/<id>/raw/models/
	Models map[string]ModelConfig `yaml:"models"`
	// v10: cable cars as scenery (specs/models.md "Lanovka").
	Cableways []Cableway `yaml:"cableways"`
}

// Cableway is one models.yaml `cableways` entry: stations in order, `h` = cable anchor above the terrain (m).
type Cableway struct {
	ID       string            `yaml:"id"`
	Stations []CablewayStation `yaml:"stations"`
}

// CablewayStation is one station of a cableway.
type CablewayStation struct {
	At [2]float64 `yaml:"at"` // lon, lat
	H  float64    `yaml:"h"`  // cable anchor above the terrain (m)
}

type ModelConfig struct {
	Select struct {
		BufferM float64      `yaml:"buffer_m"`
		Area    [][2]float64 `yaml:"area"` // lon, lat ring: the landmark's grounds beyond its own building
	} `yaml:"select"`
	Include []string `yaml:"include"`
	Exclude []string `yaml:"exclude"`
	MaxTris int      `yaml:"max_tris"`
	// v5: validate's model centre vs landmark point instead of models.max_offset_m (capped at near_m)
	MaxOffsetM float64           `yaml:"max_offset_m"`
	Roles      map[string]string `yaml:"roles"`  // source building or part id → role of its roofs
	Walls      map[string]string `yaml:"walls"`  // v2: source building or part id → role of its walls
	Towers     map[string]string `yaml:"towers"` // v3: source building id → role of its tower roofs (instead of copper)
	Bridges    struct {
		File string  `yaml:"file"` // v3: IPR "Mosty 3D" shapefile (polygonZ) in raw/models/
		IDs  []int64 `yaml:"ids"`  // ID_BUD of the bridges in the model
	} `yaml:"bridges"`
	// v7: hand-built parametric shapes (source `manual`, specs/models.md "Ruční modely").
	Manual *ManualModel `yaml:"manual"`
	// v10: a far-only silhouette (one manual part, specs/models.md "Vzdálená silueta") with the
	// terrain massif within massif_r_m of its anchor.
	Silhouette bool    `yaml:"silhouette"`
	MassifRM   float64 `yaml:"massif_r_m"`
	// v4: role overrides of one part of a source building (IPR parts have no gml:id): the part
	// whose footprint box is the smallest one containing `at` (lon, lat).
	Parts []PartRole `yaml:"parts"`
	// v6: lon, lat rings; a source polygon whose vertex mean lies inside one is dropped (NYC buildings are
	// one object per BIN without parts: a stale annex of the 2014 survey goes this way).
	Drop [][][2]float64 `yaml:"drop"`
}

// ManualModel is models.yaml `manual` (specs/models.md v7): parts of parametric shapes. Shape
// coordinates are metres from `origin` (lon, lat) in a frame turned `rot` degrees counter-clockwise
// from east; `from` footprints are Overture rings and stay where they are.
type ManualModel struct {
	Origin [2]float64   `yaml:"origin"`
	Rot    float64      `yaml:"rot"`
	Parts  []ManualPart `yaml:"parts"`
}

// ManualPart stands on the terrain by itself (specs/models.md "Pata").
type ManualPart struct {
	ID     string        `yaml:"id"`
	Shapes []ManualShape `yaml:"shapes"`
}

// ManualShape is one primitive. Footprint: `from` (Overture building or building_part id), `ring`
// (metres), `size` (rectangle w along the frame's x turned by `rot`, d) or `sides` + `r` (regular
// polygon, first vertex at `rot`), centred on `at`. Height: from `z` to `z` + `h` above the foot.
type ManualShape struct {
	Kind     string       `yaml:"kind"` // prism | pyramid | lathe | gable | hip
	From     string       `yaml:"from"`
	Ring     [][2]float64 `yaml:"ring"`
	At       [2]float64   `yaml:"at"`
	Size     [2]float64   `yaml:"size"`
	Sides    int          `yaml:"sides"`
	R        float64      `yaml:"r"`
	Rot      float64      `yaml:"rot"`
	Z        float64      `yaml:"z"`
	H        float64      `yaml:"h"`
	Scale    float64      `yaml:"scale"`    // footprint scale about its centroid (0 = 1)
	Simplify float64      `yaml:"simplify"` // `from` footprint: Douglas–Peucker tolerance, metres
	Holes    bool         `yaml:"holes"`    // `from` prism: keep the courtyards of the Overture ring
	Top      float64      `yaml:"top"`      // prism: top ring scale (frustum); pyramid: cut at this scale
	Across   bool         `yaml:"across"`   // gable, hip: ridge along the short side (a portico pediment)
	Ridge    float64      `yaml:"ridge"`    // gable, hip: roof height above z + h
	Profile  string       `yaml:"profile"`  // lathe: onion | dome | helmet
	Prof     [][2]float64 `yaml:"prof"`     // lathe: own profile, [scale, height fraction] from the bottom up
	Walls    string       `yaml:"walls"`    // role of the walls (default wall)
	Roof     string       `yaml:"roof"`     // role of the roof, slopes and lathe (default roof)
	Stripes  []string     `yaml:"stripes"`  // pyramid, lathe: roles alternating per side
	Bottom   bool         `yaml:"bottom"`   // v10: a shape above the foot also gets its underside
}

// PartRole is one models.yaml `parts` entry (specs/models.md v4). XY is `at` in local metres,
// filled by the models step.
type PartRole struct {
	At    [2]float64 `yaml:"at"`
	Walls string     `yaml:"walls"`
	Roof  string     `yaml:"roof"`
	XY    [2]float64 `yaml:"-"`
}

// TerrainTuning is tuning.yaml `terrain` (specs/terrain.md).
type TerrainTuning struct {
	Exaggeration float64            `yaml:"exaggeration"`
	GridM        float64            `yaml:"grid_m"`
	BlendM       float64            `yaml:"blend_m"`
	MaxGrade     map[string]float64 `yaml:"max_grade"`
	Bridge       struct {
		ClearWaterM float64 `yaml:"clear_water_m"`
		ClearRoadM  float64 `yaml:"clear_road_m"`
		MaxGrade    float64 `yaml:"max_grade"`
	} `yaml:"bridge"`
	Tunnel struct {
		DepthWaterM float64 `yaml:"depth_water_m"`
		DepthLandM  float64 `yaml:"depth_land_m"`
		MaxGrade    float64 `yaml:"max_grade"`
	} `yaml:"tunnel"`
	Pipeline struct {
		DemMarginM        float64 `yaml:"dem_margin_m"`
		DemGridM          float64 `yaml:"dem_grid_m"`
		DemZoom           int     `yaml:"dem_zoom"`
		CleanSigmaM       float64 `yaml:"clean_sigma_m"`
		CleanSigmaCoarseM float64 `yaml:"clean_sigma_coarse_m"`
		ProfileStepM      float64 `yaml:"profile_step_m"`
		ProfileWindowM    struct {
			Lidar  float64 `yaml:"lidar"`
			Coarse float64 `yaml:"coarse"`
		} `yaml:"profile_window_m"`
		ElevatedM         float64 `yaml:"elevated_m"`
		UnderwaterM       float64 `yaml:"underwater_m"`
		GradeTolM         float64 `yaml:"grade_tolerance_m"`
		GradePasses       int     `yaml:"grade_passes"`
		ZTolM             float64 `yaml:"z_tolerance_m"`
		RoadGapMaxM       float64 `yaml:"road_gap_max_m"`
		RoadGapShare      float64 `yaml:"road_gap_share"`
		BridgeRampMinM    float64 `yaml:"bridge_ramp_min_m"`
		BridgeMinClearM   float64 `yaml:"bridge_min_clear_m"`
		DeckGapM          float64 `yaml:"deck_gap_m"`
		BridgeOverWaterM  float64 `yaml:"bridge_over_water_m"`
		ShadeStrength     float64 `yaml:"shade_strength"`
		ProfileFairPasses int     `yaml:"profile_fair_passes"`
		ParallelRoads     struct {
			Passes  int     `yaml:"passes"`
			MarginM float64 `yaml:"margin_m"`
			MaxM    float64 `yaml:"max_m"`
			FootM   float64 `yaml:"foot_m"`
			TolM    float64 `yaml:"tol_m"`
			OverM   float64 `yaml:"over_m"`
			Share   float64 `yaml:"share"`
		} `yaml:"parallel_roads"`
		Fork struct {
			WithinM float64 `yaml:"within_m"`
			TolM    float64 `yaml:"tol_m"`
		} `yaml:"fork"`
		ElevatedFlag struct {
			AboveM  float64 `yaml:"above_m"`
			RunM    float64 `yaml:"run_m"`
			BuriedM float64 `yaml:"buried_m"`
		} `yaml:"elevated_flag"`
		Trench struct {
			MarginM float64 `yaml:"margin_m"`
			MaxM    float64 `yaml:"max_m"`
			Share   float64 `yaml:"share"`
		} `yaml:"trench"`
		RoadStrip struct {
			TolM  float64 `yaml:"tol_m"`
			Share float64 `yaml:"share"`
			MaxM  float64 `yaml:"max_m"`
		} `yaml:"road_strip"`
		ConformFit struct {
			StepM  float64 `yaml:"step_m"`
			Passes int     `yaml:"passes"`
		} `yaml:"conform_fit"`
		Sun struct {
			AzimuthDeg  float64 `yaml:"azimuth_deg"`
			AltitudeDeg float64 `yaml:"altitude_deg"`
		} `yaml:"sun"`
	} `yaml:"pipeline"`
	Lod struct {
		GridM           float64 `yaml:"grid_m"`
		Chunks          int     `yaml:"chunks"`
		BlockMergeM     float64 `yaml:"block_merge_m"`
		SimplifyM       float64 `yaml:"simplify_m"`
		ParklandHeightM float64 `yaml:"parkland_height_m"`
	} `yaml:"lod"`
}

// TreeSize is one entry of nature.tree_sizes.
type TreeSize struct {
	CrownR float64 `yaml:"crown_r"`
	Height float64 `yaml:"height"`
}

// NatureTuning is tuning.yaml `nature` (specs/nature.md).
type NatureTuning struct {
	TreeSizes        map[string]TreeSize `yaml:"tree_sizes"`
	TreesPerHa       map[string]float64  `yaml:"trees_per_ha"`
	TreesPerChunkMax int                 `yaml:"trees_per_chunk_max"`
	Wood             struct {
		CanopyHeightM float64 `yaml:"canopy_height_m"`
	} `yaml:"wood"`
	ShoreBandM   float64 `yaml:"shore_band_m"`
	TrunkRadiusM float64 `yaml:"trunk_radius_m"`
	Pipeline     struct {
		SimplifyM        float64   `yaml:"simplify_m"`
		SmallWaterM2     float64   `yaml:"small_water_m2"`
		StreamRiverM     float64   `yaml:"stream_river_m"`
		WaterNameSearchM float64   `yaml:"water_name_search_m"`
		LabelWaterHa     float64   `yaml:"label_water_ha"`
		LabelGreenHa     float64   `yaml:"label_green_ha"`
		NamedWaterHa     float64   `yaml:"named_water_ha"`
		AreaNameWaterM   float64   `yaml:"area_name_water_m"`
		AreaNameParkM    float64   `yaml:"area_name_park_m"`
		BigParkHa        float64   `yaml:"big_park_ha"`
		WoodCoverHa      float64   `yaml:"wood_cover_ha"`
		TreeSizeMix      []float64 `yaml:"tree_size_mix"`
		StreetTreeSnapM  float64   `yaml:"street_tree_snap_m"`
		TreeMinSpacingM  float64   `yaml:"tree_min_spacing_m"`
		TreeRowStepM     float64   `yaml:"tree_row_step_m"`
		DeckTreeMarginM  float64   `yaml:"deck_tree_margin_m"`
		FerryMinM        float64   `yaml:"ferry_min_m"`
	} `yaml:"pipeline"`
}

func (t *Tuning) check() error {
	b, g, r := t.Buildings, t.Ground, t.Roads
	for name, v := range map[string]float64{
		"car_scale": t.CarScale, "lane_width_m": t.LaneWidthM, "sidewalk_width_m": t.SidewalkWidthM,
		"chunk_m": float64(t.ChunkM), "roads.link_lanes": float64(r.LinkLanes), "roads.min_kept_lanes": float64(r.MinKeptLanes),
		"roads.alley_width_lanes": r.AlleyWidthLanes, "buildings.simplify_m": b.SimplifyM,
		"buildings.merge_gap_m": b.MergeGapM, "buildings.min_area_m2": b.MinAreaM2,
		"buildings.floor_height_m": b.FloorHeightM, "buildings.landmark_search_m": b.LandmarkSearchM,
		"buildings.degenerate_m2": b.DegenerateM2, "buildings.ghsl_min_m": b.GHSLMinM, "buildings.ghsl_max_m": b.GHSLMaxM,
		"ground.simplify_m": g.SimplifyM, "ground.min_area_m2": g.MinAreaM2,
		"zones.street_width_m": t.Zones.StreetWidthM, "zones.gap_margin_m": t.Zones.GapMarginM, "zones.min_barrier_m": t.Zones.MinBarrierM,
		"trams.min_track_m": t.Trams.MinTrackM, "trams.stop_spacing_m": t.Trams.StopSpacingM, "trams.stop_min_chain_m": t.Trams.StopMinChainM,
	} {
		if v <= 0 {
			return fmt.Errorf("tuning.yaml: %s missing or not positive", name)
		}
	}
	tt, tp, nt, np := t.Terrain, t.Terrain.Pipeline, t.Nature, t.Nature.Pipeline
	for name, v := range map[string]float64{
		"terrain.exaggeration": tt.Exaggeration, "terrain.grid_m": tt.GridM, "terrain.blend_m": tt.BlendM,
		"terrain.bridge.clear_water_m": tt.Bridge.ClearWaterM, "terrain.bridge.clear_road_m": tt.Bridge.ClearRoadM,
		"terrain.bridge.max_grade": tt.Bridge.MaxGrade, "terrain.tunnel.depth_water_m": tt.Tunnel.DepthWaterM,
		"terrain.tunnel.depth_land_m": tt.Tunnel.DepthLandM, "terrain.tunnel.max_grade": tt.Tunnel.MaxGrade,
		"terrain.pipeline.dem_margin_m": tp.DemMarginM, "terrain.pipeline.dem_grid_m": tp.DemGridM,
		"terrain.pipeline.dem_zoom": float64(tp.DemZoom), "terrain.pipeline.clean_sigma_m": tp.CleanSigmaM, "terrain.pipeline.clean_sigma_coarse_m": tp.CleanSigmaCoarseM,
		"terrain.pipeline.profile_step_m": tp.ProfileStepM, "terrain.pipeline.profile_window_m.lidar": tp.ProfileWindowM.Lidar,
		"terrain.pipeline.profile_window_m.coarse": tp.ProfileWindowM.Coarse, "terrain.pipeline.elevated_m": tp.ElevatedM,
		"terrain.pipeline.underwater_m": tp.UnderwaterM, "terrain.pipeline.grade_tolerance_m": tp.GradeTolM,
		"terrain.pipeline.grade_passes": float64(tp.GradePasses), "terrain.pipeline.z_tolerance_m": tp.ZTolM,
		"terrain.pipeline.road_gap_max_m": tp.RoadGapMaxM, "terrain.pipeline.bridge_ramp_min_m": tp.BridgeRampMinM, "terrain.pipeline.road_gap_share": tp.RoadGapShare,
		"terrain.pipeline.bridge_min_clear_m": tp.BridgeMinClearM, "terrain.pipeline.deck_gap_m": tp.DeckGapM, "terrain.pipeline.bridge_over_water_m": tp.BridgeOverWaterM,
		"terrain.pipeline.shade_strength": tp.ShadeStrength, "terrain.pipeline.profile_fair_passes": float64(tp.ProfileFairPasses), "terrain.pipeline.conform_fit.step_m": tp.ConformFit.StepM,
		"terrain.pipeline.road_strip.tol_m": tp.RoadStrip.TolM, "terrain.pipeline.road_strip.share": tp.RoadStrip.Share,
		"terrain.pipeline.road_strip.max_m":      tp.RoadStrip.MaxM,
		"terrain.pipeline.elevated_flag.above_m": tp.ElevatedFlag.AboveM, "terrain.pipeline.elevated_flag.run_m": tp.ElevatedFlag.RunM, "terrain.pipeline.elevated_flag.buried_m": tp.ElevatedFlag.BuriedM,
		"terrain.pipeline.trench.margin_m": tp.Trench.MarginM, "terrain.pipeline.trench.max_m": tp.Trench.MaxM, "terrain.pipeline.trench.share": tp.Trench.Share,
		"terrain.pipeline.parallel_roads.passes": float64(tp.ParallelRoads.Passes), "terrain.pipeline.parallel_roads.margin_m": tp.ParallelRoads.MarginM, "terrain.pipeline.parallel_roads.max_m": tp.ParallelRoads.MaxM,
		"terrain.pipeline.parallel_roads.foot_m": tp.ParallelRoads.FootM, "terrain.pipeline.parallel_roads.tol_m": tp.ParallelRoads.TolM, "terrain.pipeline.parallel_roads.over_m": tp.ParallelRoads.OverM, "terrain.pipeline.parallel_roads.share": tp.ParallelRoads.Share,
		"terrain.pipeline.fork.within_m": tp.Fork.WithinM, "terrain.pipeline.fork.tol_m": tp.Fork.TolM,
		"terrain.pipeline.conform_fit.passes": float64(tp.ConformFit.Passes), "terrain.pipeline.sun.altitude_deg": tp.Sun.AltitudeDeg,
		"terrain.lod.grid_m": tt.Lod.GridM, "terrain.lod.chunks": float64(tt.Lod.Chunks), "terrain.lod.block_merge_m": tt.Lod.BlockMergeM,
		"terrain.lod.simplify_m": tt.Lod.SimplifyM, "terrain.lod.parkland_height_m": tt.Lod.ParklandHeightM,
		"nature.trees_per_chunk_max": float64(nt.TreesPerChunkMax), "nature.wood.canopy_height_m": nt.Wood.CanopyHeightM,
		"nature.shore_band_m": nt.ShoreBandM, "nature.trunk_radius_m": nt.TrunkRadiusM,
		"nature.pipeline.simplify_m": np.SimplifyM, "nature.pipeline.small_water_m2": np.SmallWaterM2,
		"nature.pipeline.stream_river_m": np.StreamRiverM, "nature.pipeline.water_name_search_m": np.WaterNameSearchM,
		"nature.pipeline.label_water_ha": np.LabelWaterHa, "nature.pipeline.label_green_ha": np.LabelGreenHa,
		"nature.pipeline.named_water_ha": np.NamedWaterHa, "nature.pipeline.area_name_water_m": np.AreaNameWaterM,
		"nature.pipeline.area_name_park_m": np.AreaNameParkM, "nature.pipeline.big_park_ha": np.BigParkHa,
		"nature.pipeline.wood_cover_ha": np.WoodCoverHa, "nature.pipeline.street_tree_snap_m": np.StreetTreeSnapM,
		"nature.pipeline.tree_min_spacing_m": np.TreeMinSpacingM, "nature.pipeline.tree_row_step_m": np.TreeRowStepM, "nature.pipeline.deck_tree_margin_m": np.DeckTreeMarginM, "nature.pipeline.ferry_min_m": np.FerryMinM,
		"flow.gap_close_m": t.Flow.GapCloseM,
		"models.max_tris":  float64(t.Models.MaxTris), "models.max_tris_exception": float64(t.Models.MaxTrisException),
		"models.city_max_tris": float64(t.Models.CityMaxTris), "models.city_max_bytes": float64(t.Models.CityMaxBytes),
		"models.min_detail_m": t.Models.MinDetailM, "models.max_detail_m": t.Models.MaxDetailM, "models.detail_step_m": t.Models.DetailStepM,
		"models.near_m": t.Models.NearM, "models.hysteresis_m": t.Models.HysteresisM, "models.max_full": float64(t.Models.MaxFull),
		"models.roof_plan_max_polys": float64(t.Models.RoofPlanMaxPolys), "models.weld_m": t.Models.WeldM,
		"models.plan_simplify_m": t.Models.PlanSimplifyM, "models.replace_share": t.Models.ReplaceShare,
		"models.foot_tolerance_m": t.Models.FootTolM, "models.max_offset_m": t.Models.MaxOffsetM,
		"models.copper_min_top_m": t.Models.CopperMinTopM, "models.copper_slender": t.Models.CopperSlender,
		"models.bridge_end_m": t.Models.BridgeEndM, "models.bridge_clear_m": t.Models.BridgeClearM, "models.bridge_below_m": t.Models.BridgeBelowM,
		"models.ground_float_m": t.Models.GroundFloatM, "models.part_box_slack_m": t.Models.PartBoxSlackM,
	} {
		if v <= 0 {
			return fmt.Errorf("tuning.yaml: %s missing or not positive", name)
		}
	}
	for _, k := range []string{"motorway", "trunk", "primary", "secondary", "tertiary", "alley"} {
		if tt.MaxGrade[k] <= 0 {
			return fmt.Errorf("tuning.yaml: terrain.max_grade.%s missing", k)
		}
	}
	for _, k := range []string{"S", "M", "L"} {
		if nt.TreeSizes[k].CrownR <= 0 {
			return fmt.Errorf("tuning.yaml: nature.tree_sizes.%s missing", k)
		}
	}
	for _, k := range []string{"wood", "parkland", "garden", "cemetery"} {
		if nt.TreesPerHa[k] <= 0 {
			return fmt.Errorf("tuning.yaml: nature.trees_per_ha.%s missing", k)
		}
	}
	if len(np.TreeSizeMix) != 3 {
		return fmt.Errorf("tuning.yaml: nature.pipeline.tree_size_mix needs S, M, L")
	}
	rc := t.Race
	for name, v := range map[string]float64{
		"race.stage_m": rc.StageM, "race.target_m": rc.TargetM, "race.laps_max": float64(rc.LapsMax),
		"race.via_search_m": rc.ViaSearchM, "race.cp_every_m": rc.CpEveryM, "race.cp_turn_rad": rc.CpTurnRad,
		"race.cp_radius_m": rc.CpRadiusM, "race.grid_len_m": rc.GridLenM, "race.grid_row_m": rc.GridRowM,
		"race.grid_width_m": rc.GridWidthM, "race.grid_turn_rad": rc.GridTurnRad, "race.turn_max_rad": rc.TurnMaxRad,
	} {
		if v <= 0 {
			return fmt.Errorf("tuning.yaml: %s missing or not positive", name)
		}
	}
	for _, k := range []string{"short", "eight", "grand"} {
		if l := rc.LenM[k]; len(l) != 2 || l[0] <= 0 || l[1] < l[0] {
			return fmt.Errorf("tuning.yaml: race.len_m.%s needs [min, max]", k)
		}
	}
	if len(t.Route.ClassCost) != 8 {
		return fmt.Errorf("tuning.yaml: route.class_cost needs one cost per RoadClass (8)")
	}
	if len(r.LanesByClass) == 0 || len(b.HeightBandsM) == 0 {
		return fmt.Errorf("tuning.yaml: roads.lanes_by_class and buildings.height_bands_m are required")
	}
	return nil
}

type Landmark struct {
	ID         string  `yaml:"id"`
	Name       string  `yaml:"name"`
	Lat        float64 `yaml:"lat"`
	Lon        float64 `yaml:"lon"`
	OvertureID string  `yaml:"overture_id"`
	HeightM    float64 `yaml:"height_m"`
	Hero       bool    `yaml:"hero"`
	Blurb      string  `yaml:"blurb"`
	// Kind "plaza" marks an open space (Times Square) with no building to match.
	Kind string `yaml:"kind"`
	// DeckHeightM is the deck height above water of an iconic bridge in real metres (specs/terrain.md
	// pins; the elevation step exaggerates it like the terrain); it applies to bridge edges named
	// like the landmark.
	DeckHeightM float64 `yaml:"deck_height_m"`
	// DeckName is the road name of the bridge edges when it differs from the landmark name
	// (Istanbul: the Bosphorus Bridge is "15 Temmuz Şehitler Köprüsü" in Overture).
	DeckName string `yaml:"deck_name"`
}

// Crossing is a node where kept edges named A and B meet (as in content/bench).
type Crossing struct {
	A string `yaml:"a"`
	B string `yaml:"b"`
}

// RacePoint is a landmark id or a crossing.
type RacePoint struct {
	Landmark string
	Crossing *Crossing
}

func (p *RacePoint) UnmarshalYAML(n *yaml.Node) error {
	if n.Kind == yaml.ScalarNode {
		p.Landmark = n.Value
		return nil
	}
	p.Crossing = &Crossing{}
	return n.Decode(p.Crossing)
}

// Race is one track of races.yaml (Prompts/10 4.3).
type Race struct {
	ID    string      `yaml:"id"`
	Kind  string      `yaml:"kind"`
	Start Crossing    `yaml:"start"`
	Via   []RacePoint `yaml:"via"`
	Laps  int         `yaml:"laps"`
}

type Spot struct {
	ID       string  `yaml:"id"`
	Kind     string  `yaml:"kind"`
	Name     string  `yaml:"name"`
	Lat      float64 `yaml:"lat"`
	Lon      float64 `yaml:"lon"`
	Minigame string  `yaml:"minigame"`
	// Photo spots (specs/photo.md): the view to frame and its radius.
	Look     *LatLon `yaml:"look"`
	SubjectM float64 `yaml:"subject_m"`
}

// Content is everything citypack reads for one city.
type Content struct {
	City      City
	Tuning    Tuning
	Landmarks []Landmark
	Spots     []Spot
	Races     []Race      // races.yaml in file order; nil without the file
	Models    *ModelsFile // nil without models.yaml
}

func Load(contentDir, cityID string) (*Content, error) {
	dir := filepath.Join(contentDir, "cities", cityID)
	c := &Content{}
	if err := readYAML(filepath.Join(dir, "city.yaml"), &c.City); err != nil {
		return nil, err
	}
	c.City.Dir = dir
	if c.City.ID != cityID {
		return nil, fmt.Errorf("city.yaml id %q != %q", c.City.ID, cityID)
	}
	if c.City.OvertureRelease == "" {
		return nil, fmt.Errorf("city.yaml: overture_release must be pinned")
	}
	var err error
	if c.City.nameBlock, err = c.City.nameBlockRE(); err != nil {
		return nil, err
	}
	if err := c.City.compileNameReplace(); err != nil {
		return nil, err
	}
	if err := c.City.checkHeightSources(); err != nil {
		return nil, err
	}
	if c.City.DefaultHeightM == 0 {
		c.City.DefaultHeightM = 12
	}
	if c.City.MaxChunkKB == 0 {
		c.City.MaxChunkKB = 512
	}
	if err := readYAML(filepath.Join(contentDir, "tuning.yaml"), &c.Tuning); err != nil {
		return nil, err
	}
	if err := c.Tuning.check(); err != nil {
		return nil, err
	}
	if v := c.City.ValidateTerrain; v != nil {
		tp := &c.Tuning.Terrain.Pipeline
		tp.RoadGapShare = math.Max(tp.RoadGapShare, v.RoadGapShare)
		tp.RoadStrip.Share = math.Max(tp.RoadStrip.Share, v.RoadStripShare)
		tp.RoadStrip.MaxM = math.Max(tp.RoadStrip.MaxM, v.RoadStripMaxM)
		tp.Trench.Share = math.Max(tp.Trench.Share, v.TrenchShare)
		tp.ParallelRoads.Share = math.Max(tp.ParallelRoads.Share, v.ParallelShare)
	}
	var lm struct {
		Landmarks []Landmark `yaml:"landmarks"`
	}
	if err := readYAMLOptional(filepath.Join(dir, "landmarks.yaml"), &lm); err != nil {
		return nil, err
	}
	c.Landmarks = lm.Landmarks
	var sp struct {
		Spots []Spot `yaml:"spots"`
	}
	if err := readYAMLOptional(filepath.Join(dir, "spots.yaml"), &sp); err != nil {
		return nil, err
	}
	c.Spots = sp.Spots
	var rf struct {
		Races []Race `yaml:"races"`
	}
	if err := readYAMLOptional(filepath.Join(dir, "races.yaml"), &rf); err != nil {
		return nil, err
	}
	c.Races = rf.Races
	if p := filepath.Join(dir, "models.yaml"); fileExists(p) {
		c.Models = &ModelsFile{}
		if err := readYAML(p, c.Models); err != nil {
			return nil, err
		}
	}
	ring, err := readAreaRing(filepath.Join(dir, c.City.Area))
	if err != nil {
		return nil, err
	}
	c.City.AreaRing, c.City.CoreRing = ring, ring
	return c, nil
}

// Arteries is arteries.yaml: the wide frame of a city and which roads carry it (Prompts/12 ch. 6).
type Arteries struct {
	Frame     string   `yaml:"frame"`
	Classes   []string `yaml:"classes"`
	FastNames []string `yaml:"fast_names"` // further arteries by names.primary (closing a ring)
	LinkNames []string `yaml:"link_names"` // corridor only: roads joining an artery to the rest, city pace
	// Lanes of a one-way fast road; 0 = roads.lanes_by_class.
	Lanes               int      `yaml:"lanes"`
	MedianM             float64  `yaml:"median_m"`     // clear strip between the two directions
	TunnelsStay         bool     `yaml:"tunnels_stay"` // tunnels keep their line: a moved tube would run over its own ramps
	CorridorM           float64  `yaml:"corridor_m"`
	MinHoleKm2          float64  `yaml:"min_hole_km2"`
	CorridorRoadClasses []string `yaml:"corridor_road_classes"`
	Islands             []Island `yaml:"islands"`
	Rings               []Ring   `yaml:"rings"`
	// Forks (lon, lat): places where a car got stuck between a deck and the ramp that leaves it
	// (specs/terrain.md v9, web/scripts/driveAll.ts).
	Forks [][2]float64 `yaml:"forks"`
	// LowDeckSamples: bridge samples under the hard clearance a stacked junction may keep.
	LowDeckSamples int `yaml:"low_deck_samples"`
}

// Island is a small full-detail area by an artery: a place to go and to meet (Prompts/12 ch. 2).
type Island struct {
	ID      string     `yaml:"id"`
	Name    string     `yaml:"name"`
	At      [2]float64 `yaml:"at"` // lon, lat
	RadiusM float64    `yaml:"radius_m"`
}

// Ring is a closed lap over arteries through its points (lon, lat, clockwise), checked both ways.
type Ring struct {
	ID   string       `yaml:"id"`
	Name string       `yaml:"name"`
	Via  [][2]float64 `yaml:"via"`
}

// EnableArteries switches the city to its frame: AreaRing (bbox, chunk range) becomes the frame
// and AreaWKT the detail area once DetailWKT is set.
func (c *Content) EnableArteries() error {
	a := &Arteries{}
	if err := readYAML(filepath.Join(c.City.Dir, "arteries.yaml"), a); err != nil {
		return err
	}
	if a.CorridorM <= 0 || len(a.Classes) == 0 || len(a.CorridorRoadClasses) == 0 {
		return fmt.Errorf("arteries.yaml: classes, corridor_m and corridor_road_classes are required")
	}
	for _, i := range a.Islands {
		if i.ID == "" || i.Name == "" || i.RadiusM <= 0 {
			return fmt.Errorf("arteries.yaml: island %q needs id, name and radius_m", i.ID)
		}
	}
	for _, r := range a.Rings {
		if r.ID == "" || len(r.Via) < 3 {
			return fmt.Errorf("arteries.yaml: ring %q needs an id and at least 3 via points", r.ID)
		}
	}
	ring, err := readAreaRing(filepath.Join(c.City.Dir, a.Frame))
	if err != nil {
		return err
	}
	c.City.AreaRing, c.City.Arteries = ring, a
	// A frame ten times the centre meets more odd spots in the data; single samples only.
	tp := &c.Tuning.Terrain.Pipeline
	tp.RoadStrip.MaxM = math.Max(tp.RoadStrip.MaxM, arteriesStripMaxM)
	c.City.Arteries.LowDeckSamples = max(c.City.Arteries.LowDeckSamples, arteriesLowDeck)
	return nil
}

func readYAML(path string, v any) error {
	b, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	if err := readYAMLBytes(b, v); err != nil {
		return fmt.Errorf("%s: %w", path, err)
	}
	return nil
}

func fileExists(p string) bool { _, err := os.Stat(p); return err == nil }

func readYAMLBytes(b []byte, v any) error { return yaml.Unmarshal(b, v) }

func readYAMLOptional(path string, v any) error {
	if _, err := os.Stat(path); os.IsNotExist(err) {
		return nil
	}
	return readYAML(path, v)
}

// readAreaRing returns the outer ring of the first polygon in a GeoJSON FeatureCollection.
func readAreaRing(path string) ([][2]float64, error) {
	b, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	var fc struct {
		Features []struct {
			Geometry struct {
				Type        string         `json:"type"`
				Coordinates [][][2]float64 `json:"coordinates"`
			} `json:"geometry"`
		} `json:"features"`
	}
	if err := json.Unmarshal(b, &fc); err != nil {
		return nil, fmt.Errorf("%s: %w", path, err)
	}
	if len(fc.Features) == 0 || fc.Features[0].Geometry.Type != "Polygon" {
		return nil, fmt.Errorf("%s: expected a Polygon feature", path)
	}
	return fc.Features[0].Geometry.Coordinates[0], nil
}

// BBox of the area ring: minLon, minLat, maxLon, maxLat.
func (c *City) BBox() (float64, float64, float64, float64) {
	x1, y1, x2, y2 := 180.0, 90.0, -180.0, -90.0
	for _, p := range c.AreaRing {
		x1, x2 = min(x1, p[0]), max(x2, p[0])
		y1, y2 = min(y1, p[1]), max(y2, p[1])
	}
	return x1, y1, x2, y2
}

// AreaWKT is the full-detail area in WGS84 as WKT (with arteries: centre + corridors, with holes).
func (c *City) AreaWKT() string {
	if c.DetailWKT != "" {
		return c.DetailWKT
	}
	return RingWKT(c.AreaRing)
}

// RingWKT is a lon, lat ring as a WKT polygon.
func RingWKT(ring [][2]float64) string {
	s := "POLYGON(("
	for i, p := range ring {
		if i > 0 {
			s += ","
		}
		s += fmt.Sprintf("%.7f %.7f", p[0], p[1])
	}
	return s + "))"
}

// ProjString is the PROJ definition of the local equirectangular projection.
func (c *City) ProjString() string {
	return fmt.Sprintf("+proj=eqc +lat_ts=%.7f +lat_0=%.7f +lon_0=%.7f +R=6371008.8 +units=m +no_defs",
		c.Origin.Lat, c.Origin.Lat, c.Origin.Lon)
}

// NameSQL is the DuckDB expression for a feature's display name. Without name_langs it is
// names.primary; with them the first non-null names.common[lang] wins and names.primary is used
// only when it is in Latin script (clients' fonts carry no CJK glyphs).
func (c *City) NameSQL() string {
	if len(c.NameLangs) == 0 {
		return "names.primary"
	}
	expr := "coalesce("
	for _, l := range c.NameLangs {
		expr += fmt.Sprintf("names.common['%s'], ", l)
	}
	expr += `CASE WHEN regexp_full_match(names.primary, '[\x{20}-\x{7E}\x{A0}-\x{24F}\x{1E00}-\x{1EFF}]*') THEN names.primary END)`
	return expr
}

// nameBlockPattern joins name_block into one case-insensitive alternation.
func (c *City) nameBlockPattern() string {
	return "(?i)(?:" + strings.Join(c.NameBlock, "|") + ")"
}

func (c *City) nameBlockRE() (*regexp.Regexp, error) {
	if len(c.NameBlock) == 0 {
		return nil, nil
	}
	for _, p := range c.NameBlock {
		if _, err := regexp.Compile(p); err != nil || p == "" {
			return nil, fmt.Errorf("city.yaml name_block: bad pattern %q: %v", p, err)
		}
	}
	return regexp.Compile(c.nameBlockPattern())
}

// NameReplace shows Name for every real name that Match covers as a whole (Go regexp, any case):
// the old name of a main street must not reach an alley whose name merely contains the pattern.
type NameReplace struct {
	Match string `yaml:"match"`
	Name  string `yaml:"name"`
	re    *regexp.Regexp
}

// compileNameReplace checks and compiles name_replace.
func (c *City) compileNameReplace() error {
	for i := range c.NameReplace {
		r := &c.NameReplace[i]
		if strings.TrimSpace(r.Match) == "" || strings.TrimSpace(r.Name) == "" {
			return fmt.Errorf("city.yaml name_replace: entry %d (match %q, name %q) needs both match and name", i+1, r.Match, r.Name)
		}
		if _, err := regexp.Compile(r.Match); err != nil {
			return fmt.Errorf("city.yaml name_replace: bad pattern %q: %v", r.Match, err)
		}
		re, err := regexp.Compile("(?i)^(?:" + r.Match + ")$")
		if err != nil {
			return fmt.Errorf("city.yaml name_replace: bad pattern %q: %v", r.Match, err)
		}
		if c.NameBlocked(r.Name) {
			return fmt.Errorf("city.yaml name_replace: %q is itself hidden by name_block", r.Name)
		}
		r.re = re
	}
	return nil
}

// DisplayName is the name that reaches the pack: the first name_replace match, "" when name_block
// hides the name, otherwise the name itself. Road keeping (road_keep_names) sees the real name.
func (c *City) DisplayName(name string) string {
	for i := range c.NameReplace {
		if c.NameReplace[i].re == nil {
			if err := c.compileNameReplace(); err != nil {
				panic(err) // Load rejects bad entries
			}
		}
		if c.NameReplace[i].re.MatchString(name) {
			return c.NameReplace[i].Name
		}
	}
	if c.NameBlocked(name) {
		return ""
	}
	return name
}

// NameBlocked reports whether name_block matches this name.
func (c *City) NameBlocked(name string) bool {
	if len(c.NameBlock) == 0 || name == "" {
		return false
	}
	if c.nameBlock == nil {
		re, err := c.nameBlockRE()
		if err != nil {
			panic(err) // Load rejects bad patterns
		}
		c.nameBlock = re
	}
	return c.nameBlock.MatchString(name)
}
