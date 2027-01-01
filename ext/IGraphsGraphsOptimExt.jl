module IGraphsGraphsOptimExt

using IGraphs
using Graphs
using GraphsOptim
import GraphsOptim: maximum_weight_clique, min_vertex_cover, shortest_path

function _undirected_igraph(g::Graphs.AbstractGraph)
    Graphs.is_directed(g) &&
        throw(ArgumentError("this igraph optimization method currently supports undirected graphs only"))
    return IGraphs._to_igraph(g)
end

function _vector_list_values(list::IGraphs.IGVectorIntList)
    count = IGraphs.LibIGraph.igraph_vector_int_list_size(list.objref)
    result = Vector{Vector{Int}}(undef, count)
    for i in 0:(count - 1)
        ptr = IGraphs.LibIGraph.igraph_vector_int_list_get_ptr(list.objref, i)
        n = IGraphs.LibIGraph.igraph_vector_int_size(ptr)
        result[i + 1] = [
            IGraphs.LibIGraph.igraph_vector_int_get(ptr, j) + 1 for j in 0:(n - 1)
        ]
    end
    return result
end

"""
    maximum_weight_clique(g, IGraphAlg(); vertex_weights=ones(nv(g)))

Use igraph's maximal-clique enumeration and select the maximum-weight clique.
The graph must be undirected. This is exact but may enumerate many maximal cliques.
"""
function maximum_weight_clique(
    g::Graphs.AbstractGraph,
    ::IGraphs.IGraphAlg;
    binary::Bool=true,
    vertex_weights=ones(Float64, Graphs.nv(g)),
    optimizer=nothing,
)
    binary || throw(ArgumentError("igraph maximum clique returns an integral clique"))
    isnothing(optimizer) || throw(ArgumentError("the igraph backend does not use an optimizer"))
    ig = _undirected_igraph(g)
    any(e -> Graphs.src(e) == Graphs.dst(e), Graphs.edges(g)) &&
        throw(ArgumentError("maximum clique dispatch does not support self-loops"))
    length(vertex_weights) == Graphs.nv(g) ||
        throw(DimensionMismatch("one vertex weight is required per vertex"))
    vertex_weights isa AbstractVector{<:Real} ||
        throw(ArgumentError("vertex weights must be a real-valued vector"))
    all(isfinite, vertex_weights) ||
        throw(ArgumentError("vertex weights must be finite"))

    Graphs.nv(g) == 0 && return Int[]
    cliques = IGraphs.IGVectorIntList()
    IGraphs.LibIGraph.maximal_cliques(ig, cliques, 1, 0, -1)

    best_clique = Int[]
    best_weight = 0.0
    for clique in _vector_list_values(cliques)
        candidate = [v for v in clique if vertex_weights[v] > 0]
        candidate_weight = sum(vertex_weights[v] for v in candidate; init=0.0)
        if candidate_weight > best_weight
            best_weight = candidate_weight
            best_clique = candidate
        end
    end
    return sort!(best_clique)
end

"""
    min_vertex_cover(g, IGraphAlg(); integer=true)

Compute a minimum vertex cover as the complement of an igraph maximum
independent vertex set. The graph must be undirected.
"""
function min_vertex_cover(
    g::Graphs.AbstractGraph,
    ::IGraphs.IGraphAlg;
    integer::Bool=true,
    optimizer=nothing,
)
    integer || throw(ArgumentError("igraph minimum vertex cover is an integer solution"))
    isnothing(optimizer) || throw(ArgumentError("the igraph backend does not use an optimizer"))
    ig = _undirected_igraph(g)
    any(e -> Graphs.src(e) == Graphs.dst(e), Graphs.edges(g)) &&
        throw(ArgumentError("minimum vertex cover dispatch does not support self-loops"))
    n = Graphs.nv(g)
    n == 0 && return Int[]

    independence_number = Ref{IGraphs.LibIGraph.igraph_int_t}()
    code = ccall(
        (:igraph_independence_number, IGraphs.LibIGraph.libigraph),
        IGraphs.LibIGraph.igraph_error_t,
        (Ptr{IGraphs.LibIGraph.igraph_t}, Ptr{IGraphs.LibIGraph.igraph_int_t}),
        ig.objref,
        independence_number,
    )
    IGraphs._check_igraph_algorithm_error(code, "independence number")

    independent_sets = IGraphs.IGVectorIntList()
    code = IGraphs.LibIGraph.igraph_independent_vertex_sets(
        ig.objref, independent_sets.objref, independence_number[], independence_number[], 1
    )
    IGraphs._check_igraph_algorithm_error(code, "maximum independent set")
    sets = _vector_list_values(independent_sets)
    isempty(sets) && error("igraph did not return a maximum independent set")
    return setdiff(collect(1:n), only(sets))
end

"""
    shortest_path(g, source, target, edge_cost, IGraphAlg(); integer=true)

Compute a weighted shortest path with igraph's Dijkstra implementation.
The graph must be undirected and all edge costs must be finite and non-negative.
"""
function shortest_path(
    g::Graphs.AbstractGraph,
    source::Integer,
    target::Integer,
    edge_cost::AbstractMatrix,
    ::IGraphs.IGraphAlg;
    integer::Bool=true,
    optimizer=nothing,
)
    integer || throw(ArgumentError("igraph shortest_path returns a discrete path"))
    isnothing(optimizer) || throw(ArgumentError("the igraph backend does not use an optimizer"))
    ig = _undirected_igraph(g)
    Graphs.has_vertex(g, source) || throw(BoundsError(g, source))
    Graphs.has_vertex(g, target) || throw(BoundsError(g, target))
    size(edge_cost) == (Graphs.nv(g), Graphs.nv(g)) ||
        throw(DimensionMismatch("edge_cost must be nv(g) by nv(g)"))

    costs = Float64[]
    sizehint!(costs, Graphs.ne(g))
    for e in Graphs.edges(g)
        u, v = Graphs.src(e), Graphs.dst(e)
        isapprox(edge_cost[u, v], edge_cost[v, u]) ||
            throw(ArgumentError("undirected shortest-path edge costs must be symmetric"))
        weight = edge_cost[u, v]
        isfinite(weight) && weight >= 0 ||
            throw(ArgumentError("Dijkstra requires finite, non-negative edge costs"))
        push!(costs, Float64(weight))
    end

    weights = IGraphs.IGVectorFloat(costs)
    path = IGraphs.IGVectorInt()
    edge_path = IGraphs.IGVectorInt()
    IGraphs.LibIGraph.get_shortest_path_dijkstra(
        ig, path, edge_path, Int(source - 1), Int(target - 1), weights, IGraphs.LibIGraph.IGRAPH_ALL
    )
    result = Vector(path) .+ 1
    isempty(result) && source != target &&
        throw(ArgumentError("no path exists between source and target"))
    return result
end

end
