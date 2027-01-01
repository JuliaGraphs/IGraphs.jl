# IGraphs.jl

IGraphs.jl provides a Julia wrapper for the [igraph](https://igraph.org/) C library and a graph type compatible with the [Graphs.jl](https://github.com/JuliaGraphs/Graphs.jl) interface.

## Installation

```julia
using Pkg
Pkg.add("IGraphs")
```

## Graph construction and conversion

```julia
using Graphs
using IGraphs

# Undirected graph
g = IGraph(5)
add_edge!(g, 1, 2)
add_edge!(g, 2, 3)

# Directed graph
dg = IGraph(5, true)
add_edge!(dg, 1, 2)

# Convert Graphs.jl simple graphs to igraph and back.
sg = SimpleGraph(6)
add_edge!(sg, 1, 2)
ig = IGraph(sg)
roundtrip = SimpleGraph(ig)

sdg = SimpleDiGraph(6)
add_edge!(sdg, 1, 2)
idg = IGraph(sdg)
directed_roundtrip = SimpleDiGraph(idg)
```

Conversions use igraph's bulk edge-list APIs. They allocate independent graph
storage; they are not zero-copy views. The Julia graph and the resulting IGraph
can be mutated independently after conversion.

IGraph uses Julia's one-based vertex IDs in its Graphs.jl interface and converts
to igraph's zero-based IDs at the C boundary.

## Using the Graphs.jl interface

IGraph implements vertex and edge iteration, neighbor queries, degree queries,
edge and vertex mutation, directedness, and conversion to and from
`SimpleGraph` and `SimpleDiGraph`.

```julia
g = IGraph(path_graph(5))
nv(g)                     # 5
ne(g)                     # 4
outneighbors(g, 3)        # [2, 4]
has_edge(g, 2, 3)         # true
```

## Dispatching algorithms to igraph

Pass `IGraphAlg()` as the algorithm selector to use the igraph C implementation.
The input may be a Graphs.jl simple graph or an existing IGraph.

```julia
g = path_graph(20)

pagerank(g, IGraphAlg())
betweenness_centrality(g, IGraphAlg())
closeness_centrality(g, IGraphAlg())
eigenvector_centrality(g, IGraphAlg())
core_number(g, IGraphAlg())
diameter(g, IGraphAlg())
radius(g, IGraphAlg())
connected_components(g, IGraphAlg())
```

The currently dispatched algorithms are:

- Diameter and radius.
- PageRank.
- Betweenness, closeness, and eigenvector centrality.
- Core number.
- Modularity.
- Connected, weakly connected, and strongly connected components.
- Connectedness predicates.
- Graph isomorphism through `Graphs.Experimental.has_isomorph`.

The current dispatch methods target unweighted simple graphs. Algorithms that
accept a distance matrix or edge weights in Graphs.jl do not yet expose weighted
igraph dispatch. The igraph betweenness implementation also does not support
`endpoints=true` through this selector.

Use `igraphalg_methods()` to inspect the functions that have an IGraphAlg
method.

## Error handling

The low-level wrapper converts igraph errors into `IGraphException`. The graph
API uses these checked wrappers for operations whose C signatures are covered
by the wrapper layer, and checks return codes for C calls that use igraph's
opaque vertex and edge selector types.
