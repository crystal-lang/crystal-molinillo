require "./spec_helper"

module Molinillo
  describe Resolver do
    {% for reverse_order in [false, true] %}
      it "keeps candidates allowed by a later prerelease requirement (reverse order: {{reverse_order}})" do
        requested = [Gem::Dependency.new("c", [">= 1.0.0"]), Gem::Dependency.new("a", [">= 1.0.0"])] of Gem::Dependency | TestSpecification
        requested.reverse! if {{reverse_order}}

        result = resolve_prerelease_index(prerelease_index, requested)

        result.vertex_named!("b").payload.as(TestSpecification).version.should eq("2.0.0.beta")
      end
    {% end %}

    it "still selects a stable version without an explicit prerelease requirement" do
      requested = [Gem::Dependency.new("c", [">= 1.0.0"])] of Gem::Dependency | TestSpecification

      result = resolve_prerelease_index(prerelease_index, requested)

      result.vertex_named!("b").payload.as(TestSpecification).version.should eq("1.0.0")
    end

    it "does not keep a prerelease after backtracking removes its requirement" do
      index = prerelease_index
      index.specs["a"] = [
        prerelease_specification("a", "1.0.0"),
        prerelease_specification("a", "2.0.0", {"d" => ">= 1.0.0", "missing" => ">= 2.0.0"}),
      ]
      index.specs["missing"] = [prerelease_specification("missing", "1.0.0")]
      requested = [Gem::Dependency.new("c", [">= 1.0.0"]), Gem::Dependency.new("a", [">= 1.0.0"])] of Gem::Dependency | TestSpecification

      result = resolve_prerelease_index(index, requested)

      result.vertex_named!("a").payload.as(TestSpecification).version.should eq("1.0.0")
      result.vertex_named!("b").payload.as(TestSpecification).version.should eq("1.0.0")
      result.vertex_named("d").should be_nil
    end

    it "rejects a prerelease-only group without a prerelease requirement" do
      index = prerelease_index
      index.specs["b"].shift
      requested = [Gem::Dependency.new("c", [">= 1.0.0"])] of Gem::Dependency | TestSpecification

      expect_raises(VersionConflict) do
        resolve_prerelease_index(index, requested)
      end
    end

    it "still rejects incompatible version requirements" do
      index = prerelease_index
      index.specs["c"] = [prerelease_specification("c", "1.0.0", {"b" => ">= 3.0.0"})]
      requested = [Gem::Dependency.new("c", [">= 1.0.0"]), Gem::Dependency.new("a", [">= 1.0.0"])] of Gem::Dependency | TestSpecification

      expect_raises(VersionConflict) do
        resolve_prerelease_index(index, requested)
      end
    end

    it "rejects a later range whose only candidate is an unrequested prerelease" do
      index = prerelease_index
      index.specs["d"] = [prerelease_specification("d", "1.0.0", {"b" => "> 1.0.0"})]
      requested = [Gem::Dependency.new("c", [">= 1.0.0"]), Gem::Dependency.new("a", [">= 1.0.0"])] of Gem::Dependency | TestSpecification

      expect_raises(VersionConflict) do
        resolve_prerelease_index(index, requested)
      end
    end

    it "keeps shared dependencies when a later requirement allows a prerelease" do
      index = prerelease_index
      stable = prerelease_specification("b", "1.0.0", {"helper" => ">= 1.0.0"})
      prerelease = prerelease_specification("b", "2.0.0.beta")
      prerelease.dependencies = stable.dependencies
      index.specs["b"] = [stable, prerelease]
      index.specs["helper"] = [prerelease_specification("helper", "1.0.0")]
      requested = [Gem::Dependency.new("c", [">= 1.0.0"]), Gem::Dependency.new("a", [">= 1.0.0"])] of Gem::Dependency | TestSpecification

      result = resolve_prerelease_index(index, requested)

      result.vertex_named!("b").payload.as(TestSpecification).version.should eq("2.0.0.beta")
      result.vertex_named!("helper").payload.as(TestSpecification).version.should eq("1.0.0")
    end

    {% for allow_prerelease in [false, true] %}
      it "keeps different dependency groups separate (allow prerelease: {{allow_prerelease}})" do
        index = prerelease_index
        index.specs["b"] = [
          prerelease_specification("b", "1.0.0", {"stable_helper" => ">= 1.0.0"}),
          prerelease_specification("b", "2.0.0.beta", {"beta_helper" => ">= 1.0.0"}),
        ]
        index.specs["stable_helper"] = [prerelease_specification("stable_helper", "1.0.0")]
        index.specs["beta_helper"] = [prerelease_specification("beta_helper", "1.0.0")]
        requested = [Gem::Dependency.new("c", [">= 1.0.0"])] of Gem::Dependency | TestSpecification
        requested << Gem::Dependency.new("b", ["= 2.0.0.beta"]) if {{allow_prerelease}}

        result = resolve_prerelease_index(index, requested)

        {% if allow_prerelease %}
          result.vertex_named!("b").payload.as(TestSpecification).version.should eq("2.0.0.beta")
          result.vertex_named!("beta_helper").payload.as(TestSpecification).version.should eq("1.0.0")
          result.vertex_named("stable_helper").should be_nil
        {% else %}
          result.vertex_named!("b").payload.as(TestSpecification).version.should eq("1.0.0")
          result.vertex_named!("stable_helper").payload.as(TestSpecification).version.should eq("1.0.0")
          result.vertex_named("beta_helper").should be_nil
        {% end %}
      end
    {% end %}

    it "does not replace a locked stable version to satisfy a prerelease requirement" do
      index = prerelease_index
      base = DependencyGraph(Gem::Dependency | TestSpecification, Gem::Dependency | TestSpecification).new
      base.add_vertex("b", index.specs["b"].first, true)
      requested = [Gem::Dependency.new("c", [">= 1.0.0"]), Gem::Dependency.new("a", [">= 1.0.0"])] of Gem::Dependency | TestSpecification
      resolver = Resolver(Gem::Dependency | TestSpecification, TestSpecification).new(index, TestUI.new)

      expect_raises(VersionConflict) do
        resolver.resolve(requested, base)
      end
    end
  end
end

private def prerelease_specification(name, version, dependencies = {} of String => String)
  Molinillo::TestSpecification.from_json({name: name, version: version, dependencies: dependencies}.to_json)
end

private def prerelease_index
  Molinillo::TestIndex.new({
    "a" => [prerelease_specification("a", "1.0.0", {"d" => ">= 1.0.0"})],
    "c" => [prerelease_specification("c", "1.0.0", {"b" => ">= 1.0.0"})],
    "d" => [prerelease_specification("d", "1.0.0", {"b" => "= 2.0.0.beta"})],
    "b" => [prerelease_specification("b", "1.0.0"), prerelease_specification("b", "2.0.0.beta")],
  })
end

private def resolve_prerelease_index(index, requested)
  Molinillo::Resolver(Gem::Dependency | Molinillo::TestSpecification, Molinillo::TestSpecification)
    .new(index, Molinillo::TestUI.new)
    .resolve(requested)
end
