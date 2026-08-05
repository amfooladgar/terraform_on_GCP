import functions_framework


@functions_framework.http
def hello(request):
    """Sample HTTP-triggered function — replace with your own logic.

    Matches variables.tf's default entry_point ("hello") and runtime
    ("python312"). Deploy this as-is to confirm the template works end to
    end before swapping in real code.
    """
    name = request.args.get("name", "world")
    return f"Hello, {name}!"
