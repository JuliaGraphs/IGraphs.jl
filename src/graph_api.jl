function IGraph(n::Integer, directed::Bool=false)
    n < 0 && throw(ArgumentError("number of vertices must be non-negative"))
    g = IGraph(_uninitialized=Val(true), directed=directed)
    LibIGraph.empty(g, n, directed)
    return g
end

Base.eltype(::IGraph) = Int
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
    eid = Ref{LibIGraph.igraph_int_t}(-1)
    LibIGraph.igraph_get_eid(g.objref, eid, s - 1, d - 1, Graphs.is_directed(g), false)
    return eid[] != -1
end

function _check_vertex(g::IGraph, v::Integer)
    Graphs.has_vertex(g, v) || throw(BoundsError(g, v))
    return Int(v - 1)
end

function _igraph_neighbors(g::IGraph, v::Integer, mode)
    vid = _check_vertex(g, v)
    neis = IGVectorInt()
    LibIGraph.neighbors(g, neis, vid, mode, LibIGraph.IGRAPH_LOOPS, true)
    return [LibIGraph.vector_int_get(neis, i - 1) + 1 for i in 1:LibIGraph.vector_int_size(neis)]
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
    return LibIGraph.igraph_add_edge(g.objref, s - 1, d - 1) == 0
end

function Graphs.rem_edge!(g::IGraph, s::Integer, d::Integer)
    Graphs.has_edge(g, s, d) || return false
    eid = Ref{LibIGraph.igraph_int_t}(-1)
    LibIGraph.igraph_get_eid(g.objref, eid, s - 1, d - 1, Graphs.is_directed(g), false)
    eid[] == -1 && return false
    es = Ref{LibIGraph.igraph_es_t}()
    LibIGraph.igraph_es_1(es, eid[])
    return LibIGraph.igraph_delete_edges(g.objref, es[]) == 0
end

Graphs.rem_edge!(g::IGraph, e::Graphs.AbstractEdge) =
    Graphs.rem_edge!(g, Graphs.src(e), Graphs.dst(e))

function Graphs.add_vertex!(g::IGraph)
    return LibIGraph.igraph_add_vertices(g.objref, 1, C_NULL) == 0
end

function Graphs.add_vertices!(g::IGraph, n::Integer)
    n < 0 && throw(ArgumentError("number of vertices must be non-negative"))
    n == 0 && return 0
    LibIGraph.igraph_add_vertices(g.objref, n, C_NULL) == 0 || return 0
    return n
end

function Graphs.rem_vertex!(g::IGraph, v::Integer)
    Graphs.has_vertex(g, v) || return false
    vs = Ref{LibIGraph.igraph_vs_t}()
    LibIGraph.igraph_vs_1(vs, v - 1) == 0 || return false
    return LibIGraph.igraph_delete_vertices(g.objref, vs[]) == 0
end

function Graphs.rem_vertices!(g::IGraph, vertices::AbstractVector{<:Integer})
    all(v -> Graphs.has_vertex(g, v), vertices) || return false
    isempty(vertices) && return true
    vids = unique(Int(v - 1) for v in vertices)
    vint = IGVectorInt(collect(vids))
    vs = Ref{LibIGraph.igraph_vs_t}()
    LibIGraph.igraph_vs_vector(vs, vint.objref) == 0 || return false
    return LibIGraph.igraph_delete_vertices(g.objref, vs[]) == 0
end

function Graphs.degree(g::IGraph, v::Integer)
    return LibIGraph.degree(g, _check_vertex(g, v), LibIGraph.IGRAPH_ALL, LibIGraph.IGRAPH_LOOPS)[1]
end

function Graphs.indegree(g::IGraph, v::Integer)
    return LibIGraph.degree(g, _check_vertex(g, v), LibIGraph.IGRAPH_IN, LibIGraph.IGRAPH_LOOPS)[1]
end

function Graphs.outdegree(g::IGraph, v::Integer)
    return LibIGraph.degree(g, _check_vertex(g, v), LibIGraph.IGRAPH_OUT, LibIGraph.IGRAPH_LOOPS)[1]
end

function Graphs.has_self_loops(g::IGraph)
    res = Ref{LibIGraph.igraph_bool_t}()
    LibIGraph.igraph_has_loop(g.objref, res)
    return Bool(res[])
end

Graphs.num_self_loops(g::IGraph) =
    count(e -> Graphs.src(e) == Graphs.dst(e), Graphs.edges(g))

function Graphs.SimpleGraphs.SimpleGraph(g::IGraph{false})
    result = Graphs.SimpleGraphs.SimpleGraph{Int}(Graphs.nv(g))
    for e in Graphs.edges(g)
        Graphs.add_edge!(result, Graphs.src(e), Graphs.dst(e))
    end
    return result
end

function Graphs.SimpleGraphs.SimpleDiGraph(g::IGraph{true})
    result = Graphs.SimpleGraphs.SimpleDiGraph{Int}(Graphs.nv(g))
    for e in Graphs.edges(g)
        Graphs.add_edge!(result, Graphs.src(e), Graphs.dst(e))
    end
    return result
end

function IGraph(g::Graphs.AbstractSimpleGraph)
    n = Graphs.nv(g)
    directed = Graphs.is_directed(g)
    edges_vec = LibIGraph.igraph_int_t[]
    sizehint!(edges_vec, 2 * Graphs.ne(g))
    for e in Graphs.edges(g)
        push!(edges_vec, Graphs.src(e) - 1)
        push!(edges_vec, Graphs.dst(e) - 1)
    end
    vint = IGVectorInt(edges_vec)
    ig = IGraph(_uninitialized=Val(true), directed=directed)
    LibIGraph.igraph_create(ig.objref, vint.objref, n, directed)
    return ig
end

function Base.copy(g::IGraph{Directed}) where {Directed}
    result = IGraph(_uninitialized=Val(true), directed=Directed)
    LibIGraph.igraph_copy(result.objref, g.objref)
    return result
end
