# Dispatch selected Graphs.jl algorithms to the igraph C implementation.
import Graphs: diameter, radius, pagerank, betweenness_centrality,
    core_number, closeness_centrality, eigenvector_centrality, modularity,
    connected_components, weakly_connected_components, is_connected, is_weakly_connected
import Graphs.Experimental
import Graphs.Experimental: has_isomorph

export diameter, radius, has_isomorph, pagerank, betweenness_centrality,
    core_number, closeness_centrality, eigenvector_centrality, modularity,
    connected_components, weakly_connected_components, is_connected, is_weakly_connected

"""
    IGraphAlg()

Select the igraph C implementation for algorithms that support this dispatch.
The graph is converted to an IGraph when necessary. Currently supported
algorithms are listed by igraphalg_methods().
"""
struct IGraphAlg end

const IGraphCompatible = Graphs.AbstractGraph

function _as_igraph(g::IGraph)
    Graphs.is_directed(g) &&
        throw(ArgumentError("this IGraphAlg method currently supports undirected graphs only"))
    return g
end

function _as_igraph(g::Graphs.AbstractGraph)
    Graphs.is_directed(g) &&
        throw(ArgumentError("this IGraphAlg method currently supports undirected graphs only"))
    return _to_igraph(g)
end

function _check_igraph_algorithm_error(code, operation)
    code == 0 && return nothing
    if isassigned(last_thrown_error_ref)
        err = last_thrown_error_ref[]
        last_thrown_error_ref[] = nothing
        err isa Exception && throw(err)
    end
    error("igraph $operation failed with error code $code")
end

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
    value = LibIGraph.diameter(ig, IGNull(), IGNull(), IGNull(), false, true)[1]
    return round(Int, value)
end

function radius(g::IGraphCompatible, ::IGraphAlg)
    ig = _as_igraph(g)
    value, = LibIGraph.radius(ig, IGNull(), LibIGraph.IGRAPH_ALL)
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

function _with_all_vertices(f)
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
    _with_all_vertices() do vids
        code = LibIGraph.igraph_pagerank(
            ig.objref, C_NULL, scores.objref, eigenvalue, Float64(α), false,
            vids, LibIGraph.IGRAPH_PAGERANK_ALGO_PRPACK, C_NULL
        )
        _check_igraph_algorithm_error(code, "pagerank")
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
    _with_all_vertices() do vids
        code = LibIGraph.igraph_betweenness(
            ig.objref, C_NULL, scores.objref, vids, false, normalize
        )
        _check_igraph_algorithm_error(code, "betweenness centrality")
    end
    return Vector(scores)
end

function core_number(g::IGraphCompatible, ::IGraphAlg)
    ig = _as_igraph(g)
    LibIGraph.has_loop(ig) && throw(ArgumentError("graph must not have self-loops"))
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
    _with_all_vertices() do vids
        code = LibIGraph.igraph_closeness(
            ig.objref, scores.objref, C_NULL, C_NULL, vids,
            LibIGraph.IGRAPH_ALL, C_NULL, normalize
        )
        _check_igraph_algorithm_error(code, "closeness centrality")
    end
    return Vector(scores)
end

function eigenvector_centrality(g::IGraphCompatible, ::IGraphAlg)
    ig = _as_igraph(g)
    scores = IGVectorFloat()
    eigenvalue = Ref{LibIGraph.igraph_real_t}(0.0)
    code = LibIGraph.igraph_eigenvector_centrality(
        ig.objref, scores.objref, eigenvalue, LibIGraph.IGRAPH_ALL, C_NULL, C_NULL
    )
    _check_igraph_algorithm_error(code, "eigenvector centrality")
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
    γ = Float64(γ)
    isfinite(γ) && γ > 0 ||
        throw(ArgumentError("modularity resolution γ must be finite and positive"))

    labels = Dict{Int,Int}()
    membership_values = Int[]
    sizehint!(membership_values, length(communities))
    for label in communities
        key = Int(label)
        push!(membership_values, get!(labels, key, length(labels)))
    end

    ig = _as_igraph(g)
    membership = IGVectorInt(membership_values)
    value, = LibIGraph.modularity(ig, membership, IGNull(), γ, false)
    return value
end

function connected_components(g::IGraphCompatible, ::IGraphAlg)
    ig = _as_igraph(g)
    membership = IGVectorInt()
    component_sizes = IGVectorInt()
    component_count, = LibIGraph.connected_components(
        ig, membership, component_sizes, LibIGraph.IGRAPH_WEAK
    )

    components = [Int[] for _ in 1:component_count]
    for (vertex, label) in enumerate(Vector(membership))
        push!(components[label + 1], vertex)
    end
    return components
end

weakly_connected_components(g::IGraphCompatible, ::IGraphAlg) =
    connected_components(g, IGraphAlg())

is_connected(g::IGraphCompatible, ::IGraphAlg) =
    LibIGraph.is_connected(_as_igraph(g), LibIGraph.IGRAPH_WEAK)[1]

is_weakly_connected(g::IGraphCompatible, ::IGraphAlg) =
    is_connected(g, IGraphAlg())

# Graphs.jl declares this API separately because the implementation lives in
# the optional IGraphs package. Keep this extension loadable before that
# Graphs.jl release as well.
if isdefined(Graphs, :harmonic_centrality)
    @eval import Graphs: harmonic_centrality
    @eval export harmonic_centrality

    @eval function harmonic_centrality(
        g::IGraphCompatible,
        ::IGraphAlg;
        normalize=true,
    )
        ig = _as_igraph(g)
        scores = IGVectorFloat()
        _with_all_vertices() do vids
            code = LibIGraph.igraph_harmonic_centrality(
                ig.objref,
                scores.objref,
                vids,
                LibIGraph.IGRAPH_ALL,
                C_NULL,
                normalize,
            )
            _check_igraph_algorithm_error(code, "harmonic centrality")
        end
        return Vector(scores)
    end
end
