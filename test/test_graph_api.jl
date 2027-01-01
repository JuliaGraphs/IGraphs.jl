@testitem "IGraph graph API" begin
    using Graphs
    using IGraphs
    using Test

    @testset "directedness and bulk conversion" begin
        ug = cycle_graph(5)
        ig = IGraph(ug)
        @test !is_directed(ig)
        @test is_directed(typeof(ig)) == false
        @test nv(ig) == nv(ug)
        @test ne(ig) == ne(ug)
        @test Set(edges(SimpleGraph(ig))) == Set(edges(ug))
        @test has_edge(ig, 1, 5)
        @test has_edge(ig, 5, 1)
        @test has_edge(ig, Graphs.SimpleEdge(1, 5))
        @test !has_edge(ig, 1, 4)
        for (s, d) in ((0, 1), (1, 0), (1, 6), (6, 1), (-1, 2))
            @test !has_edge(ig, s, d)
        end
        @test all(
            has_edge(ig, s, d) == has_edge(ug, s, d)
            for s in 1:nv(ug), d in 1:nv(ug)
        )

        dg = path_digraph(4)
        idg = IGraph(dg)
        @test is_directed(idg)
        @test is_directed(typeof(idg)) == true
        @test nv(idg) == nv(dg)
        @test ne(idg) == ne(dg)
        @test Set(edges(SimpleDiGraph(idg))) == Set(edges(dg))
        @test inneighbors(idg, 3) == [2]
        @test outneighbors(idg, 3) == [4]

        directed_with_loops = SimpleDiGraph(4)
        add_edge!(directed_with_loops, 1, 4)
        add_edge!(directed_with_loops, 4, 1)
        add_edge!(directed_with_loops, 2, 2)
        @test SimpleDiGraph(IGraph(directed_with_loops)) == directed_with_loops

        undirected_with_loop = SimpleGraph(3)
        add_edge!(undirected_with_loop, 1, 1)
        add_edge!(undirected_with_loop, 1, 3)
        @test SimpleGraph(IGraph(undirected_with_loop)) == undirected_with_loop
    end

    @testset "queries and mutation" begin
        g = IGraph(3)
        @test eltype(g) == Int
        @test collect(vertices(g)) == [1, 2, 3]
        @test add_edge!(g, 1, 2)
        @test !add_edge!(g, 1, 2)
        @test !add_edge!(g, 0, 2)
        @test has_edge(g, 1, 2)
        @test has_edge(g, 2, 1)
        @test !has_edge(g, 1, 3)
        @test degree(g, 1) == 1
        @test outdegree(g, 1) == 1
        @test indegree(g, 1) == 1
        @test neighbors(g, 1) == [2]
        @test all_neighbors(g, 1) == [2]

        @test rem_edge!(g, 1, 2)
        @test !rem_edge!(g, 1, 2)
        @test add_vertex!(g)
        @test nv(g) == 4
        @test add_vertices!(g, 2) == 2
        @test nv(g) == 6
        @test rem_vertex!(g, 6)
        @test !rem_vertex!(g, 20)
        @test rem_vertices!(g, [4, 5]) == [1, 2, 3]
        @test nv(g) == 3
        @test rem_vertices!(g, Int[]; keep_order=true) == [1, 2, 3]
        @test_throws ArgumentError rem_vertices!(g, [1, 10])

        ordered = IGraph(path_graph(4))
        @test rem_vertices!(ordered, [2]; keep_order=true) == [1, 3, 4]
        @test nv(ordered) == 3
        @test has_edge(ordered, 2, 3)
        @test_throws ArgumentError add_vertices!(g, -1)
    end

    @testset "loops and copy" begin
        g = IGraph(2)
        @test add_edge!(g, 1, 1)
        @test has_self_loops(g)
        @test num_self_loops(g) == 1
        @test has_edge(g, 1, 1)

        copied = copy(g)
        @test nv(copied) == nv(g)
        @test ne(copied) == ne(g)
        @test has_edge(copied, 1, 1)
        @test has_self_loops(copied)
    end
end
