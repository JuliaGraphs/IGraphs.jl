# Using igraph algorithms

IGraphs provides optional dispatch methods for selected Graphs.jl algorithms.
Pass an IGraphAlg instance as the algorithm selector to run the igraph C
implementation instead of the default Julia implementation.

```julia
using Graphs
using IGraphs

g = path_graph(20)

diameter(g, IGraphAlg())
radius(g, IGraphAlg())
pagerank(g, IGraphAlg())
betweenness_centrality(g, IGraphAlg())
closeness_centrality(g, IGraphAlg())
eigenvector_centrality(g, IGraphAlg())
core_number(g, IGraphAlg())
connected_components(g, IGraphAlg())
```

The selector accepts any undirected Graphs.jl `AbstractGraph` or an existing
undirected `IGraph`. Other graph implementations are converted through
`SimpleGraph` before calling igraph.

## Supported operations

- diameter
- radius
- Graphs.Experimental.has_isomorph
- pagerank
- betweenness_centrality
- closeness_centrality
- eigenvector_centrality
- core_number
- modularity
- connected_components
- harmonic_centrality (available when Graphs.jl exposes the API)
- weakly_connected_components
- is_connected
- is_weakly_connected

Use igraphalg_methods() to retrieve the list of functions with an IGraphAlg
dispatch method.

## Current limitations

The current dispatch methods support unweighted, undirected graphs. Graphs.jl
graph types that are not already `IGraph` are copied through `SimpleGraph`
before being passed to igraph. Directed graph algorithm dispatch and weighted
inputs are not supported yet.
The igraph betweenness implementation does not support endpoints=true through
this selector. Graph isomorphism dispatch does not currently accept custom
vertex or edge relation callbacks.

The Graphs.jl methods remain available and unchanged. The IGraphAlg selector
opts into the igraph implementation explicitly.

## Optional ecosystem integrations

When the corresponding package is loaded, IGraphs adds optional methods that
use igraph for selected GraphsMatching and GraphsOptim operations.

### GraphsMatching

For undirected bipartite graphs:

```julia
using GraphsMatching
result = GraphsMatching.maximum_weight_matching(g, IGraphAlg())
result.weight
result.mate
```

This method uses igraph's maximum bipartite matching implementation. It rejects
non-bipartite graphs and requires finite, non-negative edge weights.

### GraphsOptim

The optional extension provides igraph-backed methods for:

- maximum-weight clique, using maximal-clique enumeration;
- minimum vertex cover, using a maximum independent vertex set;
- weighted shortest path, using Dijkstra.

These methods accept undirected Graphs.jl `AbstractGraph` inputs, including
existing `IGraph` values. Other graph types are converted to `SimpleGraph`.
The clique method is
exact, but maximal-clique enumeration can be expensive on graphs with many
maximal cliques. The shortest-path method requires symmetric, finite,
non-negative edge costs.

## Testing optional integrations

The GraphsMatching and GraphsOptim extensions have an isolated test environment
so they do not add these packages to the core IGraphs test dependencies. From
the repository root, run:

```sh
julia --project=test/optional -e 'using Pkg; Pkg.develop(path="."); Pkg.instantiate(); include("test/optional/runtests.jl")'
```
