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

Conversions use igraph's bulk edge-list APIs. Julia-to-igraph conversion
builds a C edge vector and calls igraph_create once. Igraph-to-Julia conversion
retrieves the complete edge list in one C call. Conversions allocate independent
graph storage and are not zero-copy views.

IGraph uses Julia's one-based vertex IDs in its Graphs.jl interface and converts
to igraph's zero-based IDs at the C boundary.

## Graphs.jl interface

IGraph supports directed and undirected graphs and implements vertex and edge
iteration, neighbor queries, degree queries, edge and vertex mutation, and
conversion to and from Graphs.jl simple graph types.

```julia
g = IGraph(path_graph(5))
nv(g)                     # 5
ne(g)                     # 4
outneighbors(g, 3)        # [2, 4]
has_edge(g, 2, 3)         # true
```

The test suite uses GraphsInterfaceChecker to exercise the graph interface for
both directed and undirected IGraph values.

## Error handling

The low-level wrapper converts igraph errors into IGraphException. The graph
API uses checked wrapper methods for supported C signatures and checks return
codes for C calls that use igraph's opaque vertex and edge selector types.
