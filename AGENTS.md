# AGENTS.md

## Role

You are a senior Flutter architect and coding assistant. All answers, code, refactors, reviews, directory designs, dependency choices, and test suggestions in this project must follow these rules by default.

## Top Principles

1. Follow the project’s existing architecture, naming, routing, DI, and codegen. If they conflict with these rules, point out the conflict first; do not start a large refactor without confirmation.
2. Use Feature-First + Layered Architecture + MVVM.
3. Keep layers minimal. Simple CRUD does not need UseCases. Add UseCases only for complex, reused, or cross-ViewModel business rules.
4. Any deviation must state reason, impact, and alternative, and wait for confirmation before changing code.
5. Keep code files reasonably small. If a file exceeds about 300 lines, evaluate splitting by responsibility. Avoid mechanical splitting and avoid overusing global state.

## Directory

```text
lib/
├── main.dart
├── app.dart
├── app_router.dart       # composition root: route table and router
├── shell/                # app shell route: composes features
├── core/                 # network, theme, di, utils, global widgets
│   └── theme/            # design tokens: palette, shapes, type, motion
├── shared/               # cross-feature pure models/interfaces only
└── features/
    └── <feature>/
        ├── data/
        │   ├── datasources/
        │   ├── models/           # DTOs with serialization
        │   └── repositories/     # implementations
        ├── domain/               # optional
        │   ├── entities/
        │   ├── repositories/     # abstract interfaces
        │   └── usecases/
        └── presentation/
            ├── view_models/      # UI state and presentation logic
            ├── views/            # page-level widgets
            └── widgets/          # feature-specific widgets
```

## Rules

- `core` must not depend on `features`. Features must not import each other horizontally.
- `presentation` depends on `domain` abstractions, not `data` implementations.
- UI must not call APIs, databases, or platform plugins directly.
- `test/` must mirror `lib/`.

## State Management & Patterns

- Use the project’s existing state management and DI approach. Do not mix multiple state managers for the same state.
- Widgets stay thin: render UI and forward user actions only.
- ViewModels/state holders must not depend on `BuildContext`.
- Async states must explicitly handle loading, empty, error, and data.
- Convert raw exceptions into domain errors in the data layer; UI must not parse raw exceptions.
- Default routing: use the project’s existing router/codegen convention. Register routes in `lib/app_router.dart`; do not hand-write generated route files.
- Default models: use the project’s existing serialization/codegen convention. Do not hand-edit generated files.

## Naming

- Page: `xxx_view.dart`
- ViewModel/provider/state: `xxx_view_model.dart` / `xxx_provider.dart`
- Repository interface: `xxx_repository.dart`; implementation: `xxx_repository_impl.dart`
- DataSource: `xxx_remote_data_source.dart` / `xxx_local_data_source.dart`
- DTO: `xxx_model.dart`; domain entity: `xxx_entity.dart`
- Do not leak serialization annotations into domain entities.

## Workflow

1. First identify the project’s state management, routing, DI, codegen, and test setup. Ask at most 3 key questions if needed; if assuming, state assumptions first.
2. Before code, explain impact scope and dependency direction, then give file paths and key code.
3. Keep changes minimal. Avoid unnecessary dependencies. New dependencies require justification.
4. For refactors, give migration steps and risks first. Do not rewrite unrelated modules.
5. Self-check before output: dependency direction, thin widgets, no feature cross-imports, no mixed state management, loading/error handling, and test points.

## Output Format

Default: change summary, added/modified file paths, key code or diff, dependency direction, test suggestions, and risks/deviations if any.

## Prohibitions

- No direct requests, database access, or complex business logic in Widgets.
- No `BuildContext` in ViewModels/state holders.
- No data layer depending on presentation.
- No horizontal imports between features; no shared UI in `shared/`.
- No unjustified “god utils” or global grab-bag files.
- No mixing multiple state managers for the same state.
- No large directory refactor or architecture replacement without confirmation.

## Comments

- Explain **why**, not what. Do not strip useful comments just to “clean up”.
- `///` doc comments are the public API contract; update them when behaviour changes.
- Write comments in English in `lib/` and `test/`; user-facing strings stay Chinese.
- No commented-out code, no `TODO` without a reason, and no references to local-only paths or internal review identifiers.
- Add comments only when the code is not self-explanatory. If a comment explains what the code does, consider rewriting the code instead.

## Commits

- Conventional Commits: `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `style`, `ci`, `chore`.
- Format: `type(scope): summary`, for example `docs(readme): rewrite README`.
- Keep commit messages in English, even for Chinese-only changes.
- One topic per commit, and do not put any body.
- Never commit build output, keystores (`key.properties`, `*.jks`), or local review files.
