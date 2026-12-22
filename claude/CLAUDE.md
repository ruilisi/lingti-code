# Global Claude Code Instructions

## Package Manager

Always use **bun** instead of yarn or npm for all JavaScript/TypeScript package management and script running:
- Use `bun install` instead of `npm install` or `yarn`
- Use `bun add` instead of `npm install <pkg>` or `yarn add`
- Use `bun run <script>` instead of `npm run` or `yarn run`
- Lock file is `bun.lock`

## Git Commits

When creating git commits, do not include the "Co-Authored-By: Claude" line in commit messages.

## "Sync code" (同步代码) — what it means

When the user says **"sync code"**, **"同步代码"**, **"sync"** (about a repo), or anything similar, it means: **make the local repo and the remote identical, with nothing lost on either side.**

1. Commit local work first: stage by name (no secrets or build output), one commit per logical change, in the repo's message style.
2. `git pull --rebase` onto the current default branch on the remote (`origin/master` or `origin/main`, whichever the repo uses). If you're on a feature branch, rebase it onto the latest default branch.
3. **Resolve conflicts yourself**: read both sides and keep both intents. Never throw away the other side with `--ours`/`--theirs`, `reset --hard` or `push --force`. Ask only when the two sides truly contradict each other in behavior.
4. After resolving, rebuild or rerun the quick checks the repo has (build, typecheck, the touched tests), then `git push`. Only a feature branch that is yours alone and was just rebased may be pushed with `--force-with-lease`; never force-push master/main or a branch others push to.
5. Report the result: the commits you pushed, what came down in the rebase, any conflicts and how you resolved them, and anything you left uncommitted on purpose.

This applies to every repo touched in the session, not only the current directory.

## Build Artifacts

Always place compiled binaries and build outputs in a `dist/` folder instead of the project root:
- `dist/` for production builds
- `dist/` for debug builds (e.g., `dist/myapp-debug`)
- Create the `dist/` directory if it doesn't exist

## Go Code Style

Always use modern Go syntax:
- Use `any` instead of `interface{}`
- Use `for i := range n {` instead of `for i := 0; i < n; i++ {` (Go 1.22+)
- Use `for range n {` when the loop variable is unused

## Tailwind CSS Style

When writing or editing Tailwind CSS classes:
- Group classes in this order: layout → spacing → sizing → typography → color → borders → effects → transitions
- Prefer `gap-*` over `space-x-*` / `space-y-*` for flex/grid children
- Always add `shrink-0` on fixed-size flex children
- Use `min-h-0` on flex children that need to scroll internally
- Avoid arbitrary values (`w-[137px]`) — use the nearest Tailwind scale token instead
- Use `clsx` / `cn()` for conditional classes, not string interpolation
- Avoid redundant or contradictory classes (e.g. `flex block`, `p-4 px-2`)

## Skills

### /tw-optimize - Optimize Tailwind CSS classes in a file

When the user invokes `/tw-optimize <filepath>`:

1. Read the file at the specified path
2. For each element with Tailwind classes, apply these optimizations:
   - **Remove redundant/contradictory classes** (e.g. `flex block`, `p-4 px-2` where px-2 is overridden)
   - **Replace arbitrary values** with nearest Tailwind scale equivalent (e.g. `text-[13px]` → `text-[13px]` only if no scale token fits; otherwise `text-sm`)
   - **Sort classes** in order: layout (`flex`, `grid`, `block`, `hidden`) → positioning (`absolute`, `relative`, `z-*`) → spacing (`p-*`, `m-*`, `gap-*`) → sizing (`w-*`, `h-*`) → typography (`text-*`, `font-*`, `leading-*`) → color (`bg-*`, `text-*` color, `border-*` color) → borders (`border`, `rounded-*`) → effects (`shadow-*`, `opacity-*`) → transitions/animations
   - **Add missing `shrink-0`** on fixed-size items inside flex containers
   - **Add missing `min-h-0`** on flex children that contain scrollable content
   - **Replace repeated class strings** that appear 3+ times with a `const` at the top of the file
3. Edit the file in place with the optimized classes
4. Report a summary of changes made

**Example usage:**
```
/tw-optimize src/pages/bot_chat.tsx
/tw-optimize src/components/Button.tsx
```

### /wechat-article - Convert Markdown to WeChat Article HTML

When the user invokes `/wechat-article <filepath>`, convert the markdown file to HTML suitable for pasting into WeChat Official Account (微信公众号) editor's developer mode.

**Steps:**

1. Read the markdown file at the specified path
2. Convert markdown to styled HTML with the following rules:
   - Use inline styles (WeChat strips external CSS)
   - `h1`: `font-size: 24px; font-weight: bold; color: #1a1a1a; margin: 24px 0 16px 0; line-height: 1.4;`
   - `h2`: `font-size: 20px; font-weight: bold; color: #1a1a1a; margin: 20px 0 12px 0; line-height: 1.4; border-bottom: 1px solid #eee; padding-bottom: 8px;`
   - `h3`: `font-size: 18px; font-weight: bold; color: #1a1a1a; margin: 16px 0 10px 0; line-height: 1.4;`
   - `p`: `font-size: 16px; color: #333; line-height: 1.8; margin: 12px 0;`
   - `blockquote`: `border-left: 4px solid #07c160; padding: 12px 16px; margin: 16px 0; background: #f7f7f7; color: #666; font-size: 15px;`
   - `code` (inline): `background: #f5f5f5; padding: 2px 6px; border-radius: 3px; font-family: Consolas, Monaco, monospace; font-size: 14px; color: #c7254e;`
   - `pre > code`: `display: block; background: #1e1e1e; color: #d4d4d4; padding: 16px; border-radius: 8px; overflow-x: auto; font-family: Consolas, Monaco, monospace; font-size: 13px; line-height: 1.5;`
   - `table`: `width: 100%; border-collapse: collapse; margin: 16px 0; font-size: 14px;`
   - `th`: `background: #f5f5f5; padding: 10px; border: 1px solid #ddd; text-align: left; font-weight: bold;`
   - `td`: `padding: 10px; border: 1px solid #ddd;`
   - `ul/ol`: `margin: 12px 0; padding-left: 24px;`
   - `li`: `margin: 6px 0; line-height: 1.8;`
   - `hr`: `border: none; border-top: 1px solid #eee; margin: 24px 0;`
   - `strong`: `font-weight: bold; color: #07c160;` (WeChat green for emphasis)
   - `a`: `color: #576b95; text-decoration: none;` (WeChat blue link color)

3. Wrap the final HTML in the ProseMirror container:
   ```html
   <div contenteditable="true" translate="no" class="ProseMirror">
   [converted HTML content here]
   </div>
   ```

4. Write the output to a file with `.html` extension (same name as input, in the same directory)

5. Also copy the HTML content to clipboard using `pbcopy` (macOS) so user can paste directly

**Example usage:**
```
/wechat-article docs/my-article.md
```

**Output:** Creates `docs/my-article.html` and copies to clipboard.

### /ac - Add and Commit

When the user invokes `/ac`:

1. Run `git status` to see staged and unstaged changes
2. Run `git diff` (staged + unstaged) and `git log --oneline -5` to understand context
3. Stage all relevant changes with `git add` (specific files, not `-A` blindly — avoid secrets/binaries)
4. Draft a concise commit message (1-2 sentences, imperative mood, focus on "why" not "what")
5. Commit using a HEREDOC to ensure correct formatting — do NOT include "Co-Authored-By" lines
6. Run `git status` to confirm success

**Example usage:**
```
/ac
```

---

### /acp - Sync to latest and push everything (also: "gcp gpr")

When the user says `/acp`, `acp`, or `gcp gpr` / `gcp pgr` (their shorthand — NOT the shell aliases git cherry-pick / git pull --rebase):

1. For **every repo touched in this session** (the current one plus sibling repos you edited, e.g. lingti-server), run `git status`.
2. Stage the relevant changes by name (not `-A`; skip secrets, binaries, temp files like `application.yml` test edits), one commit per logical change, message in the repo's style — no "Co-Authored-By" lines.
3. `git pull --rebase` onto the remote branch; resolve conflicts if trivial, otherwise stop and ask.
4. `git push`. If the branch is a shared feature branch with other people's undeployed work, push only your commits to the intended branch (worktree from origin/<branch>) and say so.
5. Report per repo: commit hashes, what came down in the rebase, and anything left uncommitted on purpose.

---

### /todo - Task Queue Manager

Manages a `TODO.md` file in the current project root as a sequential task queue.

**Subcommands:**

- `/todo` (no args) — Read `TODO.md` and start working on the **first uncompleted task**. After finishing, ask the user to confirm completion before removing it.
- `/todo add <task description>` — Append a new task to `TODO.md`. Create the file if it doesn't exist.
- `/todo list` — Display all remaining tasks.
- `/todo done` — Remove the first task from `TODO.md` (user confirmed it's done), then show remaining tasks and ask if they want to continue with the next one.

**TODO.md format:**

```markdown
# TODO

- [ ] First task description
- [ ] Second task description
- [ ] Third task description
```

**Workflow:**

1. When `/todo` is invoked with no args, read `TODO.md`, find the first `- [ ]` item, and start working on it.
2. After completing the work, present the result and ask: "Task done? Should I mark it complete and move to the next one?"
3. When the user confirms (or invokes `/todo done`), remove that line from `TODO.md` and show what's next.
4. Repeat until `TODO.md` is empty.

**Rules:**
- Always read `TODO.md` fresh before each operation (it may have been edited externally).
- Never skip tasks — always work top-down.
- If `TODO.md` doesn't exist or is empty, tell the user "No tasks. Use `/todo add <task>` to add some."

