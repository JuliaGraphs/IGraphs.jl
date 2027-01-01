module IGraphsGraphsMatchingExt

using IGraphs
using Graphs
using GraphsMatching
import GraphsMatching: maximum_weight_matching

"""
    maximum_weight_matching(g, IGraphAlg(), weights=nothing; eps=1e-10)

Use igraph's maximum bipartite matching implementation. The graph must be
undirected and bipartite. The returned value is a GraphsMatching.MatchingResult.
"""
function maximum_weight_matching(
    g::Graphs.AbstractGraph,
    ::IGraphs.IGraphAlg,
    weights::Union{Nothing,AbstractMatrix{<:Real}}=nothing;
    eps::Real=1e-10,
)
    Graphs.is_directed(g) && throw(ArgumentError("igraph matching requires an undirected graph"))
    partition = Graphs.bipartite_map(g)
    isnothing(partition) &&
        throw(ArgumentError("igraph maximum matching requires a bipartite graph"))
    length(partition) == Graphs.nv(g) ||
        throw(ArgumentError("Graphs.jl returned an invalid bipartition"))
    isfinite(eps) && eps > 0 || throw(ArgumentError("eps must be finite and positive"))
    if isnothing(weights)
        weights = zeros(Float64, Graphs.nv(g), Graphs.nv(g))
        for e in Graphs.edges(g)
            u, v = Graphs.src(e), Graphs.dst(e)
            weights[u, v] = weights[v, u] = 1.0
        end
    end
    size(weights) == (Graphs.nv(g), Graphs.nv(g)) ||
        throw(DimensionMismatch("weight matrix must be nv(g) by nv(g)"))

    edge_weights = Float64[]
    sizehint!(edge_weights, Graphs.ne(g))
    for e in Graphs.edges(g)
        u, v = Graphs.src(e), Graphs.dst(e)
        isapprox(weights[u, v], weights[v, u]) ||
            throw(ArgumentError("undirected matching weights must be symmetric"))
        weight = weights[u, v]
        isfinite(weight) && weight >= 0 ||
            throw(ArgumentError("igraph matching requires finite, non-negative edge weights"))
        push!(edge_weights, Float64(weight))
    end

    ig = IGraphs._to_igraph(g)
    types = IGraphs.IGVectorBool(Vector{Bool}(partition .== 2))
    cweights = IGraphs.IGVectorFloat(edge_weights)
    matching = IGraphs.IGVectorInt()
    matching_size, matching_weight = IGraphs.LibIGraph.maximum_bipartite_matching(
        ig, types, matching, cweights, Float64(eps)
    )

    mate = [v < 0 ? -1 : Int(v) + 1 for v in Vector(matching)]
    count(!=(-1), mate) == 2 * matching_size ||
        error("igraph returned an inconsistent matching vector")
    return GraphsMatching.MatchingResult(matching_weight, mate)
end

end
