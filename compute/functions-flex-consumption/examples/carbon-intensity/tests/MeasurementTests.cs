using System.Text.Json;
using Xunit;

namespace CarbonIntensity.Tests;

public class MeasurementTests
{
    private static Measurement Sample() => JsonSerializer.Deserialize<Measurement>(
        File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "measurement.json")), Measurement.Json)!;

    [Fact]
    public void WeightsEachEnergyReadingBeforeDividingByWorkDone()
    {
        var score = Sample().Calculate();
        Assert.Equal(9000m, score.OperationalGramsCo2e);
        Assert.Equal(200m, score.EmbodiedGramsCo2e);
        Assert.Equal(23m, score.GramsCo2ePerUnit);
        Assert.Equal("invoice processed", score.FunctionalUnit);
    }

    [Fact]
    public void AllowsMeasuredZero()
    {
        var measurement = Sample() with { EmbodiedGramsCo2e = 0, Energy = [new(0, 30)] };
        Assert.Equal(0m, measurement.Calculate().GramsCo2ePerUnit);
    }

    [Fact]
    public void RejectsIncompleteAndInvalidMeasurements()
    {
        var sample = Sample();
        foreach (var invalid in new[] {
            sample with { Workload = "" }, sample with { WindowEnd = sample.WindowStart },
            sample with { FunctionalUnit = null }, sample with { CompletedUnits = 0 },
            sample with { EmbodiedGramsCo2e = null }, sample with { Energy = [] },
            sample with { Energy = [null] }, sample with { Energy = [new(1, null)] },
            sample with { Energy = [new(-1, 50)] }, sample with { Energy = [new(1, -1)] }
        })
            Assert.Throws<ArgumentException>(() => invalid.Calculate());
    }
}
