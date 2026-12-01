// Documentation lint for the TypeScript convention in conventions.md. Copy this
// file into <repo root>/scratch/eslint-docs/ (see Measure), or merge its blocks
// into the project's own ESLint config (see Enforce).
import jsdoc from "eslint-plugin-jsdoc";
import tsParser from "@typescript-eslint/parser";

// Functions that aren't React components (components are PascalCase).
const functions = [
  "FunctionDeclaration:not([id.name=/^[A-Z]/])",
  "VariableDeclarator:not([id.name=/^[A-Z]/]) > ArrowFunctionExpression",
  "VariableDeclarator:not([id.name=/^[A-Z]/]) > FunctionExpression",
  "MethodDefinition > FunctionExpression",
  "TSDeclareFunction",
];

export default [
  { ignores: ["**/*.d.ts", "**/node_modules/**", "**/dist/**", "**/*.{test,spec}.{ts,tsx}"] },
  {
    ...jsdoc.configs["flat/recommended-typescript-error"],
    files: ["**/*.{ts,tsx,mts,cts}"],
  },
  {
    files: ["**/*.{ts,tsx,mts,cts}"],
    languageOptions: { parser: tsParser },
    linterOptions: { reportUnusedDisableDirectives: "off" },
    rules: {
      "jsdoc/require-jsdoc": ["error", {
        publicOnly: false,
        require: { FunctionDeclaration: true, ClassDeclaration: true, MethodDefinition: true },
        contexts: [
          "Program > VariableDeclaration > VariableDeclarator > ArrowFunctionExpression",
          "ExportNamedDeclaration > VariableDeclaration > VariableDeclarator > ArrowFunctionExpression",
          "TSInterfaceDeclaration",
          "TSTypeAliasDeclaration",
          "TSEnumDeclaration",
        ],
      }],
      // A destructured parameter is documented as a whole (`root0`), not per member.
      "jsdoc/require-param": ["error", { contexts: functions, checkDestructured: false }],
      "jsdoc/check-param-names": ["error", { checkDestructured: false }],
      "jsdoc/require-returns": ["error", { contexts: functions }],
      "jsdoc/require-throws": "error",
      "jsdoc/require-throws-type": "off",
      "jsdoc/require-description-complete-sentence": "error",
      "jsdoc/require-description": "error",
      "jsdoc/require-hyphen-before-param-description": ["error", "always"],
      "jsdoc/tag-lines": ["error", "any", { startLines: 1 }],
      "jsdoc/check-tag-names": ["error", {
        definedTags: ["remarks", "privateRemarks", "defaultValue", "typeParam", "packageDocumentation"],
      }],
    },
  },
];
