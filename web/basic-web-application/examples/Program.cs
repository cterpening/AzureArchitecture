using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Configuration;
using Microsoft.EntityFrameworkCore;
using System;
using System.Linq;
using System.Threading.Tasks;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container
builder.Services.AddApplicationInsightsTelemetry();
builder.Services.AddHealthChecks();

// Configure SQL Database connection
var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");
if (!string.IsNullOrWhiteSpace(connectionString))
{
    builder.Services.AddDbContext<AppDbContext>(options =>
        options.UseSqlServer(connectionString));
}

var app = builder.Build();

// Configure the HTTP request pipeline
if (app.Environment.IsDevelopment())
{
    app.UseDeveloperExceptionPage();
}
else
{
    app.UseExceptionHandler("/error");
    app.UseHsts();
}

app.UseHttpsRedirection();

// Health check endpoint
app.MapHealthChecks("/health");

// Root endpoint
app.MapGet("/", () => Results.Ok(new
{
    message = "Basic Web Application",
    environment = app.Environment.EnvironmentName,
    timestamp = DateTime.UtcNow
}));

if (!string.IsNullOrWhiteSpace(connectionString))
{
    app.MapGet("/api/items", async (AppDbContext db) => Results.Ok(await db.Items.ToListAsync()));
    app.MapPost("/api/items", async (AppDbContext db, Item item) =>
    {
        db.Items.Add(item);
        await db.SaveChangesAsync();
        return Results.Created($"/api/items/{item.Id}", item);
    });
    app.MapGet("/api/items/{id}", async (AppDbContext db, int id) =>
    {
        var item = await db.Items.FindAsync(id);
        return item is not null ? Results.Ok(item) : Results.NotFound();
    });
}
else
{
    static IResult DatabaseUnavailable() => Results.Problem("Configure DefaultConnection to use the items API.",
        statusCode: StatusCodes.Status503ServiceUnavailable);
    app.MapMethods("/api/items", new[] { "GET", "POST" }, DatabaseUnavailable);
    app.MapGet("/api/items/{id:int}", DatabaseUnavailable);
}

// Error handling endpoint
app.MapGet("/error", () => Results.Problem("An error occurred processing your request."));

// Initialize database
using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetService<AppDbContext>();
    if (db != null)
    {
        try
        {
            await db.Database.EnsureCreatedAsync();
        }
        catch (Exception ex)
        {
            Console.WriteLine($"Database initialization error: {ex.Message}");
        }
    }
}

app.Run();

// Database Context
public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options) { }
    
    public DbSet<Item> Items { get; set; } = null!;
}

// Model
public class Item
{
    public int Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Description { get; set; } = string.Empty;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

// Made with Bob
