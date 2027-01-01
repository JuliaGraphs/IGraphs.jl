function IGraph(n::Integer, directed::Bool=false)
    n < 0 && throw(ArgumentError("number of vertices must be non-negative"))
    g = IGraph(_uninitialized=Val(true), directed=directed)
    LibIGraph.empty(g, n, directed)
    return g
end

Base.eltype(::IGraph) = Int
Base.eltype(::Type{<:IGraph}) = Int
Base.zero(::Type{<:IGraph{Directed}}) where {Directed} = IGraph(0, Directed)

struct IGraphEdgeIterator
    g::IGraph
end

Base.length(it::IGraphEdgeIterator) = Graphs.ne(it.g)
Base.eltype(::Type{IGraphEdgeIterator}) = Graphs.SimpleGraphs.SimpleEdge{Int}

function Base.iterate(it::IGraphEdgeIterator, state=0)
    state >= Graphs.ne(it.g) && return nothing
    from, to = LibIGraph.edge(it.g, state)
    return (Graphs.SimpleGraphs.SimpleEdge(from + 1, to + 1), state + 1)
end

Graphs.edges(g::IGraph) = IGraphEdgeIterator(g)
Graphs.edgetype(::IGraph) = Graphs.SimpleGraphs.SimpleEdge{Int}
Graphs.vertices(g::IGraph) = 1:Graphs.nv(g)
Graphs.nv(g::IGraph) = LibIGraph.vcount(g)
Graphs.ne(g::IGraph) = LibIGraph.ecount(g)
Graphs.has_vertex(g::IGraph, v::Integer) = 1 <= v <= Graphs.nv(g)
Graphs.is_directed(::Type{<:IGraph{Directed}}) where {Directed} = Directed
Graphs.is_directed(::IGraph{Directed}) where {Directed} = Directed

function Graphs.has_edge(g::IGraph, s::Integer, d::Integer)
    Graphs.has_vertex(g, s) && Graphs.has_vertex(g, d) || return false
    eid, = LibIGraph.get_eid(g, s - 1, d - 1, Graphs.is_directed(g), false)
    return eid != -1
end

function _check_vertex(g::IGraph, v::Integer)
    Graphs.has_vertex(g, v) || throw(BoundsError(g, v))
    return Int(v - 1)
end

function _igraph_neighbors(g::IGraph, v::Integer, mode)
    vid = _check_vertex(g, v)
    result = IGVectorInt()
    LibIGraph.neighbors(g, result, vid, mode, LibIGraph.IGRAPH_LOOPS, true)
    return Vector(result) .+ 1
end

Graphs.inneighbors(g::IGraph, v::Integer) = _igraph_neighbors(g, v, LibIGraph.IGRAPH_IN)
Graphs.outneighbors(g::IGraph, v::Integer) = _igraph_neighbors(g, v, LibIGraph.IGRAPH_OUT)
Graphs.neighbors(g::IGraph, v::Integer) = Graphs.outneighbors(g, v)
Graphs.all_neighbors(g::IGraph, v::Integer) = _igraph_neighbors(g, v, LibIGraph.IGRAPH_ALL)

function Graphs.add_edge!(g::IGraph, e::Graphs.AbstractEdge)
    return Graphs.add_edge!(g, Graphs.src(e), Graphs.dst(e))
end

function Graphs.add_edge!(g::IGraph, s::Integer, d::Integer)
    Graphs.has_vertex(g, s) && Graphs.has_vertex(g, d) || return false
    Graphs.has_edge(g, s, d) && return false
    LibIGraph.add_edge(g, s - 1, d - 1)
    return true
end

function Graphs.rem_edge!(g::IGraph, s::Integer, d::Integer)
    Graphs.has_edge(g, s, d) || return false
    eid, = LibIGraph.get_eid(g, s - 1, d - 1, Graphs.is_directed(g), false)
    eid == -1 && return false

    selector = Ref{LibIGraph.igraph_es_t}()
    _check_igraph_error(LibIGraph.igraph_es_1(selector, eid), "create edge selector")
    try
        _check_igraph_error(LibIGraph.igraph_delete_edges(g.objref, selector[]), "delete edge")
    finally
        LibIGraph.igraph_es_destroy(selector)
    end
    return true
end

Graphs.rem_edge!(g::IGraph, e::Graphs.AbstractEdge) =
    Graphs.rem_edge!(g, Graphs.src(e), Graphs.dst(e))

function _check_igraph_error(code, operation)
    code == 0 && return nothing
    if isassigned(last_thrown_error_ref)
        err = last_thrown_error_ref[]
        last_thrown_error_ref[] = nothing
        err isa Exception && throw(err)
    end
    error("igraph $operation failed with error code $code")
end

function Graphs.add_vertex!(g::IGraph)
    _check_igraph_error(LibIGraph.igraph_add_vertices(g.objref, 1, C_NULL), "add vertex")
    return true
end

function Graphs.add_vertices!(g::IGraph, n::Integer)
    n < 0 && throw(ArgumentError("number of vertices must be non-negative"))
    n == 0 && return 0
    _check_igraph_error(LibIGraph.igraph_add_vertices(g.objref, n, C_NULL), "add vertices")
    return n
end

function Graphs.rem_vertex!(g::IGraph, v::Integer)
    Graphs.has_vertex(g, v) || return false
    selector = Ref{LibIGraph.igraph_vs_t}()
    _check_igraph_error(LibIGraph.igraph_vs_1(selector, v - 1), "create vertex selector")
    try
        _check_igraph_error(LibIGraph.igraph_delete_vertices(g.objref, selector[]), "delete vertex")
    finally
        LibIGraph.igraph_vs_destroy(selector)
    end
    return true
end

function Graphs.rem_vertices!(
    g::IGraph,
    vertices::AbstractVector{<:Integer};
    keep_order::Bool=false,
)
    n = Graphs.nv(g)
    all(v -> 1 <= v <= n, vertices) ||
        throw(ArgumentError("vertices to be removed must be in the range 1:nv(g)"))

    remove = sort!(unique!(Int.(vertices)))
    isempty(remove) && return collect(1:n)

    cids = IGVectorInt(remove .- 1)
    selector = Ref{LibIGraph.igraph_vs_t}()
    _check_igraph_error(LibIGraph.igraph_vs_vector(selector, cids.objref), "create vertex selector")
    try
        _check_igraph_error(LibIGraph.igraph_delete_vertices(g.objref, selector[]), "delete vertices")
    finally
        LibIGraph.igraph_vs_destroy(selector)
    end

    # igraph preserves the order of surviving vertices. Return the inverse map
    # in that actual order for both keep_order settings.
    removed = Set(remove)
    return [v for v in 1:n if !(v in removed)]
end

Graphs.degree(g::IGraph, v::Integer) =
    LibIGraph.degree_1(g, _check_vertex(g, v), LibIGraph.IGRAPH_ALL, LibIGraph.IGRAPH_LOOPS)[1]

Graphs.indegree(g::IGraph, v::Integer) =
    LibIGraph.degree_1(g, _check_vertex(g, v), LibIGraph.IGRAPH_IN, LibIGraph.IGRAPH_LOOPS)[1]

Graphs.outdegree(g::IGraph, v::Integer) =
    LibIGraph.degree_1(g, _check_vertex(g, v), LibIGraph.IGRAPH_OUT, LibIGraph.IGRAPH_LOOPS)[1]

Graphs.has_self_loops(g::IGraph) = LibIGraph.has_loop(g)

Graphs.num_self_loops(g::IGraph) =
    count(e -> Graphs.src(e) == Graphs.dst(e), Graphs.edges(g))

# Read the edge list in one C call, then construct Graphs.jl adjacency
# storage directly. This avoids one Julia/C mutation call per edge.
function _igraph_edgelist(g::IGraph)
    edge_data = IGVectorInt()
    LibIGraph.get_edgelist(g, edge_data, false)
    return Vector(edge_data)
end

function Graphs.SimpleGraphs.SimpleGraph(g::IGraph{false})
    n = Graphs.nv(g)
    fadjlist = [Int[] for _ in 1:n]
    data = _igraph_edgelist(g)

    for i in 1:2:length(data)
        src = Int(data[i]) + 1
        dst = Int(data[i + 1]) + 1
        push!(fadjlist[src], dst)
        src == dst || push!(fadjlist[dst], src)
    end

    loop_count = 0
    for (v, neighbors) in enumerate(fadjlist)
        sort!(neighbors)
        unique!(neighbors)
        loop_count += count(==(v), neighbors)
    end

    edge_count = (sum(length, fadjlist) + loop_count) ÷ 2
    return Graphs.SimpleGraphs.SimpleGraph{Int}(edge_count, fadjlist)
end

function Graphs.SimpleGraphs.SimpleDiGraph(g::IGraph{true})
    n = Graphs.nv(g)
    fadjlist = [Int[] for _ in 1:n]
    badjlist = [Int[] for _ in 1:n]
    data = _igraph_edgelist(g)

    for i in 1:2:length(data)
        src = Int(data[i]) + 1
        dst = Int(data[i + 1]) + 1
        push!(fadjlist[src], dst)
        push!(badjlist[dst], src)
    end

    for neighbors in fadjlist
        sort!(neighbors)
        unique!(neighbors)
    end
    for neighbors in badjlist
        sort!(neighbors)
        unique!(neighbors)
    end

    edge_count = sum(length, fadjlist)
    return Graphs.SimpleGraphs.SimpleDiGraph{Int}(edge_count, fadjlist, badjlist)
end

function IGraph(g::Graphs.AbstractSimpleGraph)
    n = Graphs.nv(g)
    directed = Graphs.is_directed(g)
    edge_data = Vector{LibIGraph.igraph_int_t}(undef, 2 * Graphs.ne(g))
    i = 1
    for e in Graphs.edges(g)
        edge_data[i] = Graphs.src(e) - 1
        edge_data[i + 1] = Graphs.dst(e) - 1
        i += 2
    end

    c_edges = IGVectorInt(edge_data)
    result = IGraph(_uninitialized=Val(true), directed=directed)
    LibIGraph.create(result, c_edges, n, directed)
    return result
end

function Base.copy(g::IGraph{Directed}) where {Directed}
    result = IGraph(_uninitialized=Val(true), directed=Directed)
    LibIGraph.copy(result, g)
    return result
end
