using System.Text.Json;
using System.Text.Json.Serialization;

namespace CarbonIntensity;

public sealed record EnergyReading(decimal? Kwh, decimal? GramsCo2ePerKwh);

public sealed record Measurement(
    string? Workload, DateTimeOffset? WindowStart, DateTimeOffset? WindowEnd,
    string? FunctionalUnit, long? CompletedUnits, decimal? EmbodiedGramsCo2e,
    IReadOnlyList<EnergyReading?>? Energy)
{
    public static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow,
        NumberHandling = JsonNumberHandling.Strict
    };

    public Score Calculate()
    {
        if (string.IsNullOrWhiteSpace(Workload) || string.IsNullOrWhiteSpace(FunctionalUnit) ||
            WindowStart is null || WindowEnd is null || WindowEnd <= WindowStart)
            throw new ArgumentException("Supply a workload, a functional unit, and an increasing measurement window.");
        if (CompletedUnits is null or <= 0 || EmbodiedGramsCo2e is null or < 0)
            throw new ArgumentException("Supply a positive unit count and nonnegative allocated embodied emissions.");
        if (Energy is null || Energy.Count == 0)
            throw new ArgumentException("Supply at least one metered or estimated energy reading.");

        decimal operational = 0;
        foreach (var reading in Energy)
        {
            if (reading?.Kwh is not decimal kwh || kwh < 0 ||
                reading.GramsCo2ePerKwh is not decimal intensity || intensity < 0)
                throw new ArgumentException("Each energy reading needs nonnegative kWh and grams CO2e per kWh.");
            operational += kwh * intensity;
        }
        return new Score(Workload, WindowStart.Value, WindowEnd.Value, FunctionalUnit, CompletedUnits.Value,
            operational, EmbodiedGramsCo2e.Value, (operational + EmbodiedGramsCo2e.Value) / CompletedUnits.Value);
    }
}

public sealed record Score(string Workload, DateTimeOffset WindowStart, DateTimeOffset WindowEnd,
    string FunctionalUnit, long CompletedUnits, decimal OperationalGramsCo2e, decimal EmbodiedGramsCo2e,
    decimal GramsCo2ePerUnit);
