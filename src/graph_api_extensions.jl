# Dispatch selected Graphs.jl algorithms to the igraph C implementation.
import Graphs: diameter, radius, pagerank, betweenness_centrality,
    core_number, closeness_centrality, eigenvector_centrality, modularity,
    connected_components, weakly_connected_components, strongly_connected_components,
    is_connected, is_weakly_connected, is_strongly_connected
import Graphs.Experimental
import Graphs.Experimental: has_isomorph

export diameter, radius, has_isomorph, pagerank, betweenness_centrality,
    core_number, closeness_centrality, eigenvector_centrality, modularity,
    connected_components, weakly_connected_components, strongly_connected_components,
    is_connected, is_weakly_connected, is_strongly_connected

"""
    IGraphAlg()

Select the igraph C implementation for algorithms that support this dispatch.
The graph is converted to an IGraph when necessary. Currently supported
algorithms are listed by igraphalg_methods().
"""
struct IGraphAlg end

const IGraphCompatible = Union{IGraph, Graphs.AbstractSimpleGraph}
_as_igraph(g::IGraph) = g
_as_igraph(g::Graphs.AbstractSimpleGraph) = IGraph(g)

"""Lists all functions for which an IGraphAlg method is defined."""
function igraphalg_methods()
    filter(names(@__MODULE__)) do name
        f = getproperty(@__MODULE__, name)
        f isa Function || return false
        any(methods(f)) do method
            sig = method.sig isa UnionAll ? method.sig.body : method.sig
            any(t -> t isa Type && t <: IGraphAlg, sig.parameters)
        end
    end
end

function diameter(g::IGraphCompatible, ::IGraphAlg)
    ig = _as_igraph(g)
    value, = LibIGraph.diameter(
        ig, IGNull(), IGNull(), IGNull(), Graphs.is_directed(g), true
    )
    return round(Int, value)
end

function radius(g::IGraphCompatible, ::IGraphAlg)
    ig = _as_igraph(g)
    mode = Graphs.is_directed(g) ? LibIGraph.IGRAPH_OUT : LibIGraph.IGRAPH_ALL
    value, = LibIGraph.radius(ig, IGNull(), mode)
    return round(Int, value)
end

function has_isomorph(
    g1::IGraphCompatible,
    g2::IGraphCompatible,
    ::IGraphAlg;
    vertex_relation=nothing,
    edge_relation=nothing,
)
    (isnothing(vertex_relation) && isnothing(edge_relation)) ||
        throw(ArgumentError("igraph dispatch does not support vertex_relation or edge_relation"))
    return LibIGraph.isomorphic(_as_igraph(g1), _as_igraph(g2))[1]
end

function _with_all_vertices(f, ig)
    selector = Ref{LibIGraph.igraph_vs_t}(LibIGraph.igraph_vss_all())
    try
        return f(selector[])
    finally
        LibIGraph.igraph_vs_destroy(selector)
    end
end

function _igraph_pagerank(g::IGraphCompatible, α::Real)
    0 <= α <= 1 || throw(ArgumentError("PageRank damping factor must be between 0 and 1"))
    ig = _as_igraph(g)
    scores = IGVectorFloat()
    eigenvalue = Ref{LibIGraph.igraph_real_t}(0.0)
    _with_all_vertices(ig) do vids
        code = LibIGraph.igraph_pagerank(
            ig.objref,
            C_NULL,
            scores.objref,
            eigenvalue,
            Float64(α),
            Graphs.is_directed(g),
            vids,
            LibIGraph.IGRAPH_PAGERANK_ALGO_PRPACK,
            C_NULL,
        )
        _check_igraph_error(code, "pagerank")
    end
    return Vector(scores)
end

pagerank(g::IGraphCompatible, ::IGraphAlg; α=0.85) = _igraph_pagerank(g, α)
pagerank(g::IGraphCompatible, α::Real, ::IGraphAlg) = _igraph_pagerank(g, α)

function betweenness_centrality(
    g::IGraphCompatible,
    ::IGraphAlg;
    normalize=true,
    endpoints=false,
)
    endpoints && throw(ArgumentError("igraph betweenness does not support endpoints=true"))
    ig = _as_igraph(g)
    scores = IGVectorFloat()
    _with_all_vertices(ig) do vids
        code = LibIGraph.igraph_betweenness(
            ig.objref,
            C_NULL,
            scores.objref,
            vids,
            Graphs.is_directed(g),
            normalize,
        )
        _check_igraph_error(code, "betweenness centrality")
    end
    return Vector(scores)
end

function core_number(g::IGraphCompatible, ::IGraphAlg)
    Graphs.has_self_loops(g) && throw(ArgumentError("graph must not have self-loops"))
    ig = _as_igraph(g)
    scores = IGVectorInt()
    LibIGraph.coreness(ig, scores, LibIGraph.IGRAPH_ALL)
    return Vector(scores)
end

function closeness_centrality(
    g::IGraphCompatible,
    ::IGraphAlg;
    normalize=true,
)
    ig = _as_igraph(g)
    scores = IGVectorFloat()
    _with_all_vertices(ig) do vids
        code = LibIGraph.igraph_closeness(
            ig.objref,
            scores.objref,
            C_NULL,
            C_NULL,
            vids,
            Graphs.is_directed(g) ? LibIGraph.IGRAPH_OUT : LibIGraph.IGRAPH_ALL,
            C_NULL,
            normalize,
        )
        _check_igraph_error(code, "closeness centrality")
    end
    return Vector(scores)
end

function eigenvector_centrality(g::IGraphCompatible, ::IGraphAlg)
    ig = _as_igraph(g)
    scores = IGVectorFloat()
    mode = Graphs.is_directed(g) ? LibIGraph.IGRAPH_OUT : LibIGraph.IGRAPH_ALL
    eigenvalue = Ref{LibIGraph.igraph_real_t}(0.0)
    code = LibIGraph.igraph_eigenvector_centrality(
        ig.objref, scores.objref, eigenvalue, mode, C_NULL, C_NULL
    )
    _check_igraph_error(code, "eigenvector centrality")
    return abs.(Vector(scores))
end

function modularity(
    g::IGraphCompatible,
    communities::AbstractVector{<:Integer},
    ::IGraphAlg;
    γ=1.0,
)
    length(communities) == Graphs.nv(g) ||
        throw(DimensionMismatch("one community label is required for each vertex"))
    γ > 0 || throw(ArgumentError("modularity resolution γ must be positive"))

    labels = Dict{Int,Int}()
    membership_values = Int[]
    sizehint!(membership_values, length(communities))
    for label in communities
        key = Int(label)
        push!(membership_values, get!(labels, key, length(labels)))
    end

    ig = _as_igraph(g)
    membership = IGVectorInt(membership_values)
    value, = LibIGraph.modularity(
        ig, membership, IGNull(), Float64(γ), Graphs.is_directed(g)
    )
    return value
end

function _igraph_components(g::IGraphCompatible, mode)
    ig = _as_igraph(g)
    membership = IGVectorInt()
    component_sizes = IGVectorInt()
    component_count, = LibIGraph.connected_components(
        ig, membership, component_sizes, mode
    )

    components = [Int[] for _ in 1:component_count]
    for (vertex, label) in enumerate(Vector(membership))
        push!(components[label + 1], vertex)
    end
    return components
end

connected_components(g::IGraphCompatible, ::IGraphAlg) =
    _igraph_components(g, LibIGraph.IGRAPH_WEAK)

weakly_connected_components(g::IGraphCompatible, ::IGraphAlg) =
    _igraph_components(g, LibIGraph.IGRAPH_WEAK)

strongly_connected_components(g::IGraphCompatible, ::IGraphAlg) =
    _igraph_components(g, LibIGraph.IGRAPH_STRONG)

is_connected(g::IGraphCompatible, ::IGraphAlg) =
    LibIGraph.is_connected(_as_igraph(g), LibIGraph.IGRAPH_WEAK)[1]

is_weakly_connected(g::IGraphCompatible, ::IGraphAlg) =
    LibIGraph.is_connected(_as_igraph(g), LibIGraph.IGRAPH_WEAK)[1]

is_strongly_connected(g::IGraphCompatible, ::IGraphAlg) =
    LibIGraph.is_connected(_as_igraph(g), LibIGraph.IGRAPH_STRONG)[1]
