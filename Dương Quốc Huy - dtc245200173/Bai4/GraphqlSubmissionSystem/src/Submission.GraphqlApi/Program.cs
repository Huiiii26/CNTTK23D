var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();

app.MapGet("/", () => Results.Ok(new
{
    service = "Submission.GraphqlApi",
    graphqlEndpoint = "/graphql"
}));

app.MapGet("/api/assignments", () => Results.Ok(Assignment.SampleData));
app.MapGet("/api/assignments/{id:int}", (int id) =>
    Assignment.SampleData.FirstOrDefault(assignment => assignment.Id == id) is { } assignment
        ? Results.Ok(assignment)
        : Results.NotFound());

app.Run();
