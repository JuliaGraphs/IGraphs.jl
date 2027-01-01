"""
    community_leiden(g::Graphs.AbstractGraph; resolution=1.0, beta=0.01,
                     n_iterations=-1, weights=nothing)

Run igraph's Leiden community detection algorithm.

Returns a named tuple containing the one-based `membership` vector,
`n_communities`, and modularity `quality`. The graph must be undirected.
`weights`, when supplied, must contain one finite non-negative value per edge.
A value of `n_iterations=-1` runs until convergence.
"""
function community_leiden(
    g::Graphs.AbstractGraph;
    resolution::Real=1.0,
    beta::Real=0.01,
    n_iterations::Integer=-1,
    weights=nothing,
)
    Graphs.is_directed(g) &&
        throw(ArgumentError("the igraph Leiden implementation requires an undirected graph"))
    resolution = Float64(resolution)
    isfinite(resolution) && resolution > 0 ||
        throw(ArgumentError("resolution must be finite and positive"))
    beta = Float64(beta)
    isfinite(beta) && beta >= 0 ||
        throw(ArgumentError("beta must be finite and non-negative"))
    (n_iterations == -1 || n_iterations > 0) ||
        throw(ArgumentError("n_iterations must be -1 or a positive integer"))

    ig = _to_igraph(g)
    edge_weights = _algorithm_weights(ig, weights)
    membership = IGVectorInt()
    n_communities, quality = LibIGraph.community_leiden(
        ig,
        edge_weights,
        IGNull(),
        IGNull(),
        resolution,
        beta,
        false,
        Int(n_iterations),
        membership,
    )
    return (
        membership=Vector(membership) .+ 1,
        n_communities=n_communities,
        quality=quality,
    )
end

"""
    modularity_matrix(g::Graphs.AbstractGraph; resolution=1.0, weights=nothing)

Return the igraph modularity matrix for `g` as a Julia matrix.

The graph must be undirected. `weights`, when supplied, must contain one
finite non-negative value per edge.
"""
function modularity_matrix(
    g::Graphs.AbstractGraph;
    resolution::Real=1.0,
    weights=nothing,
)
    Graphs.is_directed(g) &&
        throw(ArgumentError("the igraph modularity-matrix implementation currently requires an undirected graph"))
    resolution = Float64(resolution)
    isfinite(resolution) && resolution > 0 ||
        throw(ArgumentError("resolution must be finite and positive"))

    ig = _to_igraph(g)
    edge_weights = _algorithm_weights(ig, weights)
    result = IGMatrixFloat()
    LibIGraph.modularity_matrix(
        ig,
        edge_weights,
        resolution,
        result,
        Graphs.is_directed(ig),
    )
    return Matrix(result)
end

function _to_igraph(g::IGraph)
    return g
end

function _to_igraph(g::Graphs.AbstractGraph)
    Graphs.is_directed(g) &&
        throw(ArgumentError("the current IGraph constructor supports undirected graphs only"))

    n = Graphs.nv(g)
    edge_data = Vector{LibIGraph.igraph_int_t}(undef, 2 * Graphs.ne(g))
    i = 1
    for e in Graphs.edges(g)
        edge_data[i] = Graphs.src(e) - 1
        edge_data[i + 1] = Graphs.dst(e) - 1
        i += 2
    end

    c_edges = IGVectorInt(edge_data)
    result = IGraph(_uninitialized=Val(true))
    LibIGraph.create(result, c_edges, n, false)
    return result
end

function _algorithm_weights(g::IGraph, weights)
    isnothing(weights) && return IGNull()
    weights isa AbstractVector{<:Real} ||
        throw(ArgumentError("weights must be a vector of real edge weights"))
    length(weights) == Graphs.ne(g) ||
        throw(DimensionMismatch("one weight is required for each edge"))
    all(w -> isfinite(w) && w >= 0, weights) ||
        throw(ArgumentError("edge weights must be finite and non-negative"))
    converted = Float64.(weights)
    all(isfinite, converted) ||
        throw(ArgumentError("edge weights must be representable as finite Float64 values"))
    return IGVectorFloat(converted)
end
