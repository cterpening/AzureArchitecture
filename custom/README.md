# Custom Patterns

This folder contains IaC patterns that were authored independently for this repository. They are **not** direct mappings of a specific [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/) article.

## What belongs here

- New patterns for Azure services or scenarios not covered by an Architecture Center article
- Opinionated reference implementations based on Azure service documentation, best practices, or real-world experience
- Experimental or composite patterns that combine multiple services in ways not described by a single Architecture Center page

## What does NOT belong here

- Patterns that implement a specific Architecture Center article — those go in the standard category folder (e.g., `networking/`, `compute/`) with `origin: azure-architecture-center` in the catalog

## Folder structure

```
custom/
  <category>/
    <pattern-slug>/
      terraform/
        main.tf
      bicep/
        main.bicep
        main.json
      README.md
      ARCHITECTURE.md
```

Categories mirror the top-level categories used in the rest of the repo (`ai-ml`, `compute`, `networking`, etc.).

## Catalog entry convention

Each pattern here must have an entry in `catalog/azure-architecture-catalog.yaml` with:

```yaml
- id: <slug>
  name: <Name>
  category: custom
  status: implemented
  path: custom/<category>/<slug>/
  source: <best available Microsoft docs link — service overview or feature doc>
  origin: custom
  ...
```

## Existing custom patterns

Patterns created before this folder existed were placed in the standard category folders and are grandfathered there for consistency. They are also marked `origin: custom` in the catalog.
