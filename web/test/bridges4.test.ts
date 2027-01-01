// A quarter of the per-city tests of bridges.test.ts (see PART there), in a worker of its own.
(globalThis as { bridgePart?: number }).bridgePart = 3;
await import('./bridges.test');

export {};
