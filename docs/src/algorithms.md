[object Object]
## Algorithms not currently provided by Graphs.jl

IGraphs also exposes the following algorithms directly, without an
`IGraphAlg()` selector:

- `IGraphs.community_leiden(g; resolution=1.0, beta=0.01)` returns a named tuple with
  one-based community membership, the number of communities, and quality.
- `IGraphs.modularity_matrix(g; resolution=1.0, weights=nothing)` returns the
  modularity matrix as a Julia matrix.

Both accept Graphs.jl graph types and existing `IGraph` values. Leiden
community detection currently requires an undirected graph; the modularity
matrix implementation supports directed and undirected graphs.
