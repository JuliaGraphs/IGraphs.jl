@testitem "GraphsMatching igraph integration" begin
    using Graphs
    using GraphsMatching
    using IGraphs
    using Test

    g = path_graph(4)
    weights = zeros(Float64, 4, 4)
    weights[1, 2] = weights[2, 1] = 5.0
    weights[2, 3] = weights[3, 2] = 1.0
    weights[3, 4] = weights[4, 3] = 4.0

    result = GraphsMatching.maximum_weight_matching(g, IGraphAlg(), weights)
    @test result.weight ≈ 9.0
    @test result.mate == [2, 1, 4, 3]

    unweighted = GraphsMatching.maximum_weight_matching(g, IGraphAlg())
    @test unweighted.weight ≈ 2.0
    @test count(!=(-1), unweighted.mate) == 4

    @test_throws ArgumentError GraphsMatching.maximum_weight_matching(cycle_graph(3), IGraphAlg())
end

@testitem "GraphsOptim igraph integration" begin
    using Graphs
    using GraphsOptim
    using IGraphs
    using Test

    g = path_graph(4)
    costs = ones(Float64, 4, 4)
    @test GraphsOptim.shortest_path(g, 1, 4, costs, IGraphAlg()) == [1, 2, 3, 4]

    cover = GraphsOptim.min_vertex_cover(g, IGraphAlg())
    @test length(cover) == 2
    @test all(e -> src(e) in cover || dst(e) in cover, edges(g))

    complete = complete_graph(4)
    clique = GraphsOptim.maximum_weight_clique(
        complete, IGraphAlg(); vertex_weights=[1.0, 2.0, 3.0, 4.0]
    )
    @test Set(clique) == Set(1:4)

    @test_throws ArgumentError GraphsOptim.shortest_path(
        g, 1, 4, -ones(4, 4), IGraphAlg()
    )
end
