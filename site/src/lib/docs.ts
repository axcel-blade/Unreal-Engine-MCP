import type { MarkdownInstance } from "astro";
import pyproject from "../../../pyproject.toml?raw";

export const REPO = "https://github.com/axcel-blade/Unreal-Engine-MCP";
/** The package version in pyproject.toml, which release.yml raises. */
export const VERSION = pyproject.match(/^version\s*=\s*"([^"]+)"/m)?.[1] ?? "dev";

/** docs/*.md from the repository root; the site never keeps its own copy. */
const files = import.meta.glob<MarkdownInstance<Record<string, unknown>>>("../../../docs/*.md", { eager: true });

export interface Doc {
  slug: string;
  file: string;
  title: string;
  group: string;
  order: number;
  entry: MarkdownInstance<Record<string, unknown>>;
}

/** Sidebar order and grouping; unknown docs land under "Reference" alphabetically. */
const LAYOUT: Record<string, [group: string, order: number]> = {
  INSTALLATION: ["Get started", 1],
  GETTING_STARTED: ["Get started", 2],
  CLIENTS: ["Get started", 3],
  CONFIGURATION: ["Get started", 4],
  TROUBLESHOOTING: ["Get started", 5],
  MCP_TOOLS: ["Reference", 1],
  MCP_RESOURCES: ["Reference", 2],
  MCP_PROMPTS: ["Reference", 3],
  COMPATIBILITY: ["Reference", 4],
  LIMITATIONS: ["Reference", 5],
  ARCHITECTURE: ["Project", 1],
  COMMUNICATION_PROTOCOL: ["Project", 2],
  DEVELOPMENT: ["Project", 3],
  SECURITY_MODEL: ["Project", 4],
  TESTING: ["Project", 5],
  TEST_REPORT: ["Project", 6],
  IMPLEMENTATION_STATUS: ["Project", 7],
  DECISIONS: ["Project", 8],
  GIT_FLOW: ["Project", 9],
};
export const GROUPS = ["Get started", "Reference", "Project"];

export const docs: Doc[] = Object.entries(files)
  .map(([path, entry]) => {
    const file = path.split("/").pop()!.replace(/\.md$/, "");
    const heading = entry.getHeadings().find((h) => h.depth === 1)?.text;
    const [group, order] = LAYOUT[file] ?? ["Reference", 99];
    return { slug: file.toLowerCase().replace(/_/g, "-"), file, title: heading ?? file.replace(/_/g, " "), group, order, entry };
  })
  .sort((a, b) => GROUPS.indexOf(a.group) - GROUPS.indexOf(b.group) || a.order - b.order || a.title.localeCompare(b.title));

/** Prefix a site path with the configured base ("/Unreal-Engine-MCP"). */
export const href = (path: string): string => `${import.meta.env.BASE_URL.replace(/\/$/, "")}${path}`;
