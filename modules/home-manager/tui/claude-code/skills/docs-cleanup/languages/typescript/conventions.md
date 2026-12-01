# TypeScript

Files: *.ts, *.tsx, *.mts, *.cts

Run every tool the way the project runs its other frontend tools, from the directory that holds its `package.json`.

## Convention

TSDoc comments (`/** … */`) without types; types belong in the signatures.

- One-line summary: a complete sentence that starts with a capital letter and ends in a period. If more is needed: a blank line, a longer body, then the tags.
- **Which declarations:** every module-level function, arrow function, class, method, interface, type alias, and enum, exported or not. Not inline callbacks or event handlers inside components, and not test cases.
- **Functions, methods, and hooks** get these tags, in this order:
  - `@param name - Description.` for every parameter, in signature order.
  - `@returns Description.` whenever the function returns a value (not for `void` or `Promise<void>`).
  - `@throws {@link ErrorType} When ….` for every error it throws itself or deliberately lets propagate as part of its contract.
- **React components** (PascalCase functions that return JSX): the summary says what the component shows. No `@param` or `@returns`; instead every field of the props type gets its own one-line `/** … */`.
- **Classes:** the summary goes on the class; constructor parameters go under `@param` on the constructor.
- **Types and interfaces:** a summary on the declaration, and a one-line comment on each member whose name and type don't say everything.
- **No types in tags** (`{string}`): TypeScript already has them.
- **Inline code** in single backticks; references to other declarations as `{@link Name}`.
- **Generated files** (marked as generated, or written by a script in `package.json`) are never edited by hand: change the generator's input and regenerate.

```tsx
/** Props of {@link RunCard}. */
type RunCardProps = {
  /** Directory name of the run. */
  name: string;
  /** Called with the run's name when the card is clicked. */
  onOpen: (name: string) => void;
};

/** A clickable card for one run. */
export function RunCard({ name, onOpen }: RunCardProps) {
  return <button onClick={() => onOpen(name)}>{name}</button>;
}

/**
 * Download a URL, retrying on transient errors.
 *
 * @param url - Absolute URL to fetch.
 * @param retries - Attempts before giving up.
 * @returns The response body.
 * @throws {@link FetchError} If every attempt fails.
 */
export async function fetchBody(url: string, retries = 3): Promise<string> {
  …
}
```

## Measure

ESLint with `eslint-plugin-jsdoc`, installed in a throwaway folder so the project's `package.json` and lock file stay untouched. From the repository root:

```bash
npm install --prefix scratch/eslint-docs eslint eslint-plugin-jsdoc @typescript-eslint/parser "typescript@>=4.8.4 <6.1.0"
cp <this folder>/eslint.config.mjs scratch/eslint-docs/
scratch/eslint-docs/node_modules/.bin/eslint -c scratch/eslint-docs/eslint.config.mjs <source dirs> --format json > scratch/eslint-docs/report.json
node -e 'const c={};for(const f of require("./scratch/eslint-docs/report.json"))for(const m of f.messages)c[m.ruleId]=(c[m.ruleId]||0)+1;console.log(c)'
```

- The TypeScript pin is for the parser only; it doesn't need to match the project's version. typescript-eslint's parser needs TypeScript's JavaScript API, which TypeScript 7 no longer ships.
- `eslint-plugin-jsdoc` needs a recent Node; its `engines` field says which. If the project's Node is older, use the newest plugin version that supports it.
- The config ignores `*.d.ts`, tests, `dist/`, and `node_modules/`. Add the project's generated files to its `ignores`.

## Enforce

- Add `eslint`, `eslint-plugin-jsdoc`, and `@typescript-eslint/parser` as dev dependencies with the project's package manager. If the project's TypeScript is newer than typescript-eslint supports, keep the lint in its own folder instead and say so in CLAUDE.md.
- Merge the blocks of `eslint.config.mjs` into the project's ESLint config (or add the file if there is none), with `files` and `ignores` adjusted to the project's source directories and generated files.
- Add a script such as `"lint:docs": "eslint <source dirs>"` to `package.json`, and a hook in the same style as the project's other hooks that runs it from the frontend directory.

## Known conflicts

- `jsdoc/require-throws-type` wants a JSDoc type in braces after `@throws`; the convention uses `{@link ErrorType}`, so the rule is off.
- Components are recognized by their PascalCase name, so `@param` and `@returns` aren't checked for PascalCase functions. A PascalCase function that isn't a component needs them by hand.
- `jsdoc/require-description-complete-sentence` flags a summary that starts with code or a lowercase word. Rephrase it to start with a capital letter.
- TSDoc tags that JSDoc doesn't know (`@remarks`, `@privateRemarks`, `@defaultValue`, `@typeParam`, `@packageDocumentation`) are declared in the config.
- A destructured parameter, such as `([start, end]: number[])`, is documented as a whole under the name `eslint-plugin-jsdoc` gives it (`@param root0 - …`). The config turns off `checkDestructured`, which would demand a `@param` per member (`root0."0"` for an array).
- `jsdoc/require-returns` counts `return f()` as returning a value even in an `async` function that resolves to `void`, so such a function needs an `@returns` saying when it resolves.

## Docs-only check

`node docs_only.mjs [REF]` covers TypeScript and JavaScript files. It needs `@babel/parser`, installed outside the project's manifests:

```bash
npm install --prefix scratch/node-tools @babel/parser
```

It compares syntax trees, so comments, TSDoc, JSX comments (`{/* … */}`), quote style, semicolons, trailing commas, parentheses, line breaks, and JSX text that renders the same may change, and nothing else. It errs on the strict side: inserting `{" "}` or switching between `<div />` and `<div></div>` counts as a code change even where the rendered output is the same, so review those by hand. It uses Babel's parser rather than TypeScript's because TypeScript 7 no longer ships a JavaScript compiler API.
