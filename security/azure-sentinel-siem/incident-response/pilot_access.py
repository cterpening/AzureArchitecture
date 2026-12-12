"""Apply the pilot block after an application's normal Entra authentication."""

from uuid import UUID


def access_allowed(container, authenticated_object_id):
    prefix = str(UUID(authenticated_object_id)) + "/"
    entries = container.list_blob_names(name_starts_with=prefix, results_per_page=1)
    return next(iter(entries), None) is None
