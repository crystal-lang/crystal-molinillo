require "./spec_helper"

private def test_dependency_graph
  graph = Molinillo::DependencyGraph(String, String).new
  root = graph.add_vertex("Root", "Root", true)
  root2 = graph.add_vertex("Root2", "Root2", true)
  child = graph.add_child_vertex("Child", "Child", %w(Root), "Child")
  {graph: graph, root: root, root2: root2, child: child}
end

describe Molinillo::DependencyGraph do
  describe "in general" do
    it "returns root vertices by name" do
      data = test_dependency_graph
      data[:graph].root_vertex_named("Root").should eq(data[:root])
    end

    it "returns vertices by name" do
      data = test_dependency_graph
      data[:graph].vertex_named("Root").should eq(data[:root])
      data[:graph].vertex_named("Child").should eq(data[:child])
    end

    it "returns nil for non-existent root vertices" do
      data = test_dependency_graph
      data[:graph].root_vertex_named("missing").should be_nil
    end

    it "returns nil for non-existent vertices" do
      data = test_dependency_graph
      data[:graph].vertex_named("missing").should be_nil
    end
  end

  describe "detaching a vertex" do
    it "detaches a root vertex without successors" do
      graph = Molinillo::DependencyGraph(String, String).new
      root = graph.add_vertex("root", "root", true)
      graph.detach_vertex_named(root.name)
      graph.vertex_named(root.name).should be_nil
      graph.vertices.should be_empty
    end

    it "detaches a root vertex with successors" do
      graph = Molinillo::DependencyGraph(String, String).new
      root = graph.add_vertex("root", "root", true)
      child = graph.add_child_vertex("child", "child", %w(root), "child")
      graph.detach_vertex_named(root.name)
      graph.vertex_named(root.name).should be_nil
      graph.vertex_named(child.name).should be_nil
      graph.vertices.should be_empty
    end

    it "detaches a root vertex with successors with other parents" do
      graph = Molinillo::DependencyGraph(String, String).new
      root = graph.add_vertex("root", "root", true)
      root2 = graph.add_vertex("root2", "root2", true)
      child = graph.add_child_vertex("child", "child", %w(root root2), "child")
      graph.detach_vertex_named(root.name)
      graph.vertex_named(root.name).should be_nil
      graph.vertex_named(child.name).should eq(child)
      child.predecessors.should eq([root2])
      graph.vertices.size.should eq(2)
    end

    it "detaches a vertex with predecessors" do
      graph = Molinillo::DependencyGraph(String, String).new
      parent = graph.add_vertex("parent", "parent", true)
      child = graph.add_child_vertex("child", "child", %w(parent), "child")
      graph.detach_vertex_named(child.name)
      graph.vertex_named(child.name).should be_nil
      graph.vertices.should eq({parent.name => parent})
      parent.outgoing_edges.should be_empty
    end
  end

  describe "paths and cycles" do
    it "raises CircularDependencyError when vertices were inserted out of topological order" do
      graph = Molinillo::DependencyGraph(String, String).new
      b = graph.add_vertex("b", "b", true)
      a = graph.add_vertex("a", "a", true)
      c = graph.add_vertex("c", "c", false)

      graph.add_edge(a, b, "b")
      graph.add_edge(b, c, "c")

      error = expect_raises(Molinillo::CircularDependencyError(String, String)) do
        graph.add_edge(c, a, "a")
      end
      error.vertices.should eq([a, b, c])
    end

    it "raises CircularDependencyError for a self-loop" do
      graph = Molinillo::DependencyGraph(String, String).new
      a = graph.add_vertex("a", "a", true)

      error = expect_raises(Molinillo::CircularDependencyError(String, String)) do
        graph.add_edge(a, a, "a")
      end
      error.vertices.should eq([a])
    end

    it "returns the shortest path independent of insertion order" do
      graph = Molinillo::DependencyGraph(String, String).new
      mid = graph.add_vertex("mid", "mid", false)
      target = graph.add_vertex("target", "target", false)
      detour = graph.add_vertex("detour", "detour", false)
      start = graph.add_vertex("start", "start", true)

      graph.add_edge(start, detour, "detour")
      graph.add_edge(detour, mid, "mid")
      graph.add_edge(mid, target, "target")
      graph.add_edge(start, target, "target")

      graph.path(start, target).should eq([start, target])
    end

    it "raises ArgumentError when no path exists" do
      graph = Molinillo::DependencyGraph(String, String).new
      a = graph.add_vertex("a", "a", true)
      b = graph.add_vertex("b", "b", true)

      expect_raises(ArgumentError, "There is no path from a to b") do
        graph.path(a, b)
      end
    end
  end
end
