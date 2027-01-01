# Algorithm integrations

## Graphs.jl algorithms

Pass `IGraphAlg()` to select the igraph C implementation for an existing
Graphs.jl algorithm. The current methods support undirected graphs and accept
either an existing `IGraph` or another Graphs.jl `AbstractGraph` (converted
to the native representation).

Supported algorithms:

- `diameter` and `radius`
- `has_isomorph`
- `pagerank`
- `betweenness_centrality`
- `core_number`
- `closeness_centrality`
- `eigenvector_centrality`
- `modularity`
- `connected_components`, `weakly_connected_components`
- `is_connected`, `is_weakly_connected`
- `harmonic_centrality`, when the installed Graphs.jl version declares it

```julia
using Graphs, IGraphs

g = path_graph(10)
diameter(g, IGraphAlg())
pagerank(g, IGraphAlg())
betweenness_centrality(g, IGraphAlg())
```

Use `igraphalg_methods()` to inspect the algorithms with an `IGraphAlg`
method in the installed version.

```@docs
IGraphs.IGraphAlg
IGraphs.igraphalg_methods
```

## Optional GraphsMatching and GraphsOptim integrations

Install and load `GraphsMatching` or `GraphsOptim` alongside IGraphs.jl to
activate the weak-dependency extensions.

- `GraphsMatching.maximum_weight_matching(g, IGraphAlg(); eps=...)` uses
  igraph's maximum-weight bipartite matching. The graph must be undirected
  and bipartite, and the weight matrix must be symmetric.
- `GraphsOptim.maximum_weight_clique(g, IGraphAlg(); vertex_weights=...)`
  enumerates maximal cliques and selects the maximum-weight result. This is
  exact, but enumeration can be exponential.
- `GraphsOptim.min_vertex_cover(g, IGraphAlg())` computes the complement of
  a maximum independent vertex set.
- `GraphsOptim.shortest_path(g, source, target, edge_cost, IGraphAlg())`
  uses Dijkstra with symmetric, finite, non-negative edge costs.

These implementations return discrete/integer solutions and do not use an
external optimizer object. Directed graphs are rejected by these extensions.

## Algorithms not currently provided by Graphs.jl

IGraphs also exposes the following algorithms directly, without an
`IGraphAlg()` selector:

- `IGraphs.community_leiden(g; resolution=1.0, beta=0.01)` returns a named
  tuple with one-based community membership, the number of communities, and
  modularity quality.
- `IGraphs.modularity_matrix(g; resolution=1.0, weights=nothing)` returns
  the modularity matrix as a Julia matrix.

Leiden community detection currently requires an undirected graph; the
modularity matrix implementation supports directed and undirected graphs.

```@docs
IGraphs.community_leiden
IGraphs.modularity_matrix
```
