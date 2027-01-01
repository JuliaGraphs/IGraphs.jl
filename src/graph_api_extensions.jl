# Explicit import/export of the functions that have IGraphAlg dispatch.
import Graphs: diameter, radius, pagerank, betweenness_centrality,
    core_number, closeness_centrality, eigenvector_centrality, modularity,
    connected_components, strongly_connected_components
import Graphs.Experimental
import Graphs.Experimental: has_isomorph

export diameter, radius, has_isomorph, pagerank, betweenness_centrality,
    core_number, closeness_centrality, eigenvector_centrality, modularity,
    connected_components, strongly_connected_components

struct IGraphAlg end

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

function _check_igraph_result(code, operation)
    code == 0 || error("igraph $operation failed with error code $code")
    return nothing
end

function diameter(g::Graphs.AbstractSimpleGraph, ::IGraphAlg)
    return LibIGraph.diameter(IGraph(g), IGNull(), IGNull(), IGNull(), false, false)[1]
end

function radius(g::Graphs.AbstractSimpleGraph, ::IGraphAlg)
    return LibIGraph.radius(IGraph(g), IGNull(), LibIGraph.IGRAPH_ALL)[1]
end

function has_isomorph(g1::Graphs.AbstractSimpleGraph, g2::Graphs.AbstractSimpleGraph, ::IGraphAlg)
    return LibIGraph.isomorphic(IGraph(g1), IGraph(g2))[1]
end

function _igraph_pagerank(g::Graphs.AbstractSimpleGraph, α::Real)
    0 <= α <= 1 || throw(ArgumentError("PageRank damping factor must be between 0 and 1"))
    ig = IGraph(g)
    scores = IGVectorFloat()
    eigenvalue = Ref{LibIGraph.igraph_real_t}(0.0)
    code = LibIGraph.igraph_pagerank(
        ig.objref,
        C_NULL,
        scores.objref,
        eigenvalue,
        Float64(α),
        Graphs.is_directed(g),
        LibIGraph.igraph_vss_all(),
        LibIGraph.IGRAPH_PAGERANK_ALGO_PRPACK,
        C_NULL,
    )
    _check_igraph_result(code, "pagerank")
    return collect(scores)
end

pagerank(g::Graphs.AbstractSimpleGraph, ::IGraphAlg; α=0.85) = _igraph_pagerank(g, α)
pagerank(g::Graphs.AbstractSimpleGraph, α::Real, ::IGraphAlg) = _igraph_pagerank(g, α)

function betweenness_centrality(
    g::Graphs.AbstractSimpleGraph,
    ::IGraphAlg;
    normalize=true,
    endpoints=false,
)
    endpoints && throw(ArgumentError("igraph betweenness does not implement endpoints=true"))
    ig = IGraph(g)
    scores = IGVectorFloat()
    code = LibIGraph.igraph_betweenness(
        ig.objref,
        C_NULL,
        scores.objref,
        LibIGraph.igraph_vss_all(),
        Graphs.is_directed(g),
        normalize,
    )
    _check_igraph_result(code, "betweenness")
    return collect(scores)
end

function core_number(g::Graphs.AbstractSimpleGraph, ::IGraphAlg)
    ig = IGraph(g)
    scores = IGVectorInt()
    mode = Graphs.is_directed(g) ? LibIGraph.IGRAPH_OUT : LibIGraph.IGRAPH_ALL
    code = LibIGraph.igraph_coreness(ig.objref, scores.objref, mode)
    _check_igraph_result(code, "coreness")
    return collect(scores)
end

function closeness_centrality(g::Graphs.AbstractSimpleGraph, ::IGraphAlg; normalize=true)
    ig = IGraph(g)
    scores = IGVectorFloat()
    mode = Graphs.is_directed(g) ? LibIGraph.IGRAPH_OUT : LibIGraph.IGRAPH_ALL
    code = LibIGraph.igraph_closeness(
        ig.objref,
        scores.objref,
        C_NULL,
        C_NULL,
        LibIGraph.igraph_vss_all(),
        mode,
        C_NULL,
        normalize,
    )
    _check_igraph_result(code, "closeness")
    return collect(scores)
end

function eigenvector_centrality(g::Graphs.AbstractSimpleGraph, ::IGraphAlg)
    ig = IGraph(g)
    scores = IGVectorFloat()
    eigenvalue = Ref{LibIGraph.igraph_real_t}(0.0)
    mode = Graphs.is_directed(g) ? LibIGraph.IGRAPH_OUT : LibIGraph.IGRAPH_ALL
    code = LibIGraph.igraph_eigenvector_centrality(
        ig.objref, scores.objref, eigenvalue, mode, C_NULL, C_NULL
    )
    _check_igraph_result(code, "eigenvector centrality")
    return abs.(collect(scores))
end

function modularity(
    g::Graphs.AbstractSimpleGraph,
    communities::AbstractVector{<:Integer},
    ::IGraphAlg;
    γ=1.0,
)
    length(communities) == Graphs.nv(g) ||
        throw(DimensionMismatch("one community label is required for each vertex"))
    γ > 0 || throw(ArgumentError("modularity resolution γ must be positive"))

    # igraph expects compact, zero-based membership labels. Map arbitrary
    # integer labels without changing which vertices belong to each group.
    labels = Dict{Int,Int}()
    membership_values = Int[]
    sizehint!(membership_values, length(communities))
    for label in communities
        key = Int(label)
        push!(membership_values, get!(labels, key, length(labels)))
    end

    ig = IGraph(g)
    membership = IGVectorInt(membership_values)
    result = Ref{LibIGraph.igraph_real_t}(0.0)
    code = LibIGraph.igraph_modularity(
        ig.objref, membership.objref, C_NULL, Float64(γ), Graphs.is_directed(g), result
    )
    _check_igraph_result(code, "modularity")
    return result[]
end

function _igraph_components(g::Graphs.AbstractSimpleGraph, mode)
    ig = IGraph(g)
    membership = IGVectorInt()
    component_sizes = IGVectorInt()
    component_count = Ref{LibIGraph.igraph_int_t}(0)
    code = LibIGraph.igraph_connected_components(
        ig.objref, membership.objref, component_sizes.objref, component_count, mode
    )
    _check_igraph_result(code, "connected components")

    components = [Int[] for _ in 1:Int(component_count[])]
    for (vertex, label) in enumerate(collect(membership))
        push!(components[Int(label) + 1], vertex)
    end
    return components
end

connected_components(g::Graphs.AbstractSimpleGraph, ::IGraphAlg) =
    _igraph_components(g, LibIGraph.IGRAPH_WEAK)

strongly_connected_components(g::Graphs.AbstractSimpleGraph, ::IGraphAlg) =
    _igraph_components(g, LibIGraph.IGRAPH_STRONG)
