using BenchmarkTools
using IGraphs
using Graphs

# Compare the bulk converters against the former per-edge C-call approach.
function slow_igraph(g::Graphs.AbstractSimpleGraph)
    result = IGraph(nv(g))
    for e in edges(g)
        add_edge!(result, src(e), dst(e))
    end
    return result
end

function slow_simplegraph(g::IGraph)
    result = SimpleGraph(nv(g))
    for e in edges(g)
        add_edge!(result, src(e), dst(e))
    end
    return result
end

const SUITE = BenchmarkGroup()
SUITE["conversion"] = BenchmarkGroup()

for n in (100, 1_000, 10_000)
    graph = cycle_graph(n)
    igraph = IGraph(graph)

    group = BenchmarkGroup()
    group["Graphs.SimpleGraph -> IGraph (bulk)"] = @benchmarkable IGraph($graph)
    group["Graphs.SimpleGraph -> IGraph (per-edge)"] = @benchmarkable slow_igraph($graph)
    group["IGraph -> Graphs.SimpleGraph (bulk)"] = @benchmarkable SimpleGraph($igraph)
    group["IGraph -> Graphs.SimpleGraph (per-edge)"] = @benchmarkable slow_simplegraph($igraph)
    SUITE["conversion"][string(n, " vertices")] = group
end

if abspath(PROGRAM_FILE) == @__FILE__
    results = run(SUITE; verbose=true)
    show(stdout, MIME"text/plain"(), results)
    println()
end
