using Graphs
using GraphsMatching
using GraphsOptim
using IGraphs
using Test

@testset "GraphsMatching igraph integration" begin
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
    @test_throws ArgumentError GraphsMatching.maximum_weight_matching(g, IGraphAlg(); eps=0)
    @test_throws ArgumentError GraphsMatching.maximum_weight_matching(g, IGraphAlg(); eps=Inf)
    @test_throws DimensionMismatch GraphsMatching.maximum_weight_matching(
        g, IGraphAlg(), zeros(2, 2)
    )
    negative = copy(weights)
    negative[1, 2] = negative[2, 1] = -1.0
    @test_throws ArgumentError GraphsMatching.maximum_weight_matching(g, IGraphAlg(), negative)
    nonfinite = copy(weights)
    nonfinite[1, 2] = nonfinite[2, 1] = Inf
    @test_throws ArgumentError GraphsMatching.maximum_weight_matching(g, IGraphAlg(), nonfinite)
    asymmetric = copy(weights)
    asymmetric[1, 2] = 2.0
    @test_throws ArgumentError GraphsMatching.maximum_weight_matching(g, IGraphAlg(), asymmetric)
    @test_throws ArgumentError GraphsMatching.maximum_weight_matching(
        SimpleDiGraph(4), IGraphAlg()
    )
    direct = IGraph(g)
    @test GraphsMatching.maximum_weight_matching(direct, IGraphAlg()).weight ≈ 2.0
end

@testset "GraphsOptim igraph integration" begin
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
    @test_throws ArgumentError GraphsOptim.shortest_path(
        g, 1, 4, ones(4, 4), IGraphAlg(); integer=false
    )
    @test_throws ArgumentError GraphsOptim.shortest_path(
        g, 1, 4, ones(4, 4), IGraphAlg(); optimizer=:unused
    )
    @test_throws BoundsError GraphsOptim.shortest_path(
        g, 0, 4, ones(4, 4), IGraphAlg()
    )
    @test_throws BoundsError GraphsOptim.shortest_path(
        g, 1, 5, ones(4, 4), IGraphAlg()
    )
    @test_throws DimensionMismatch GraphsOptim.shortest_path(
        g, 1, 4, ones(3, 3), IGraphAlg()
    )
    asymmetric = ones(4, 4)
    asymmetric[1, 2] = 2.0
    @test_throws ArgumentError GraphsOptim.shortest_path(
        g, 1, 4, asymmetric, IGraphAlg()
    )
    nonfinite = ones(4, 4)
    nonfinite[1, 2] = nonfinite[2, 1] = Inf
    @test_throws ArgumentError GraphsOptim.shortest_path(
        g, 1, 4, nonfinite, IGraphAlg()
    )

    @test_throws ArgumentError GraphsOptim.maximum_weight_clique(
        g, IGraphAlg(); binary=false
    )
    @test_throws ArgumentError GraphsOptim.maximum_weight_clique(
        g, IGraphAlg(); optimizer=:unused
    )
    @test_throws DimensionMismatch GraphsOptim.maximum_weight_clique(
        g, IGraphAlg(); vertex_weights=[1.0]
    )
    @test_throws ArgumentError GraphsOptim.maximum_weight_clique(
        g, IGraphAlg(); vertex_weights=[1.0, 2.0, Inf, 4.0]
    )
    @test_throws ArgumentError GraphsOptim.maximum_weight_clique(
        g, IGraphAlg(); vertex_weights=["a", "b", "c", "d"]
    )
    @test_throws ArgumentError GraphsOptim.min_vertex_cover(g, IGraphAlg(); integer=false)
    @test_throws ArgumentError GraphsOptim.min_vertex_cover(g, IGraphAlg(); optimizer=:unused)
    @test_throws ArgumentError GraphsOptim.maximum_weight_clique(
        SimpleDiGraph(4), IGraphAlg()
    )
    @test_throws ArgumentError GraphsOptim.min_vertex_cover(
        SimpleDiGraph(4), IGraphAlg()
    )

    looped = SimpleGraph(2)
    add_edge!(looped, 1, 1)
    @test_throws ArgumentError GraphsOptim.maximum_weight_clique(looped, IGraphAlg())
    @test_throws ArgumentError GraphsOptim.min_vertex_cover(looped, IGraphAlg())
    @test_throws ArgumentError GraphsOptim.shortest_path(
        SimpleDiGraph(4), 1, 4, ones(4, 4), IGraphAlg()
    )

    direct = IGraph(g)
    @test GraphsOptim.shortest_path(direct, 1, 4, costs, IGraphAlg()) == [1, 2, 3, 4]
    @test GraphsOptim.shortest_path(g, Int32(1), Int32(4), costs, IGraphAlg()) == [1, 2, 3, 4]
    @test length(GraphsOptim.min_vertex_cover(direct, IGraphAlg())) == 2
    @test Set(GraphsOptim.maximum_weight_clique(
        IGraph(complete), IGraphAlg(); vertex_weights=[1.0, 2.0, 3.0, 4.0]
    )) == Set(1:4)
end
