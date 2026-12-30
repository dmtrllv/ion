# Ion

An experimental game engine for procedural and open world games.

## 1. ECS

### 1.1 Todo: 
- The ecs architecture.
- How platforms work.
- Scheduling and multi threading.

## 2. Graphics

### 2.1 Rendering

- The main architecture is clustered forward rendering but I will possibly create a hybrid.
- Passes: Opaque, transparent, shadow, depth and volumetric.
- GPU-driven rendering: Visibility determination, depth sorting, LOD selection and draw generation are handled on the GPU where practical.
- Sorting by camera distance/depth. Still need to figure out if I should do this on the CPU or GPU since I think some data structures use for example with physics can benefit the sorting (or maybe have it already sorted).
- I try to share visibility data like culling, sorting and LOD selection.

### 2.2 Shader stages

I just learned about more shader stages than the normal vertex, fragment and compute shaders.

- Vertex and Fragment: for conventional geometry rendering.
- Compute: Procedural generation, culling, sorting, LOD selection and other GPU workloads.
- Task / Mesh: meshlets, geometry generation and culling.
- Tessellation: Optional adaptive surface subdivision.
- Ray tracing: Potential support for ray-traced rendering techniques.
- I will omit geometry shaders since its a bit bad performance

### 2.3 Spatial data structures and queries

Some possible structures:
- BVH
- Octree
- Quadtree
- Uniform grid

They are used for frustum culling, occlusion culling, spatial overlap, distance and nearest object queries. 
And if possible they can be reused for other things like physics.
This will need some experimentation with what work good for which end goal.

### 2.4 LOD

- Predefined models and meshes should have their own LOD's, or a single high detailed mesh so the gpu can aproximate lower detail meshes
- Procedural geometry will be generated from data maps, such as height, biome and material maps which should have the highest detail needed. It can resample to lower the detail for higher LOD levels.
- Procedural generated meshes will be cached based on the distance. So a when a mesh sits in the middle of a LOD length/distance when moving the camera the renderer should know that that mesh wont change LOD levels and can keep it cached. While meshes on the borders should cache both LOD levels. Only when it reseach a certain treshold within an LOD it should discard the not needed cached mesh.
- To determine the LOD level it should taking both distance and geometric complexity into account.

### 5. TODO:
- Post processing.
- Render graphs.
- Materials.
- Data streaming.
- Lighting and shading.

## TODO (Other systems):
- Physics.
- Input (keyboard, mouse, game-pads).
- Asset management.
- Scripting (js/ts with v8?).
- Audio.
- Networking.
- Serialization to save and load game data.