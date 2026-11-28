#!/bin/bash
set -e

# 1. Identify Git tags
LATEST_TAG=$(git describe --tags --abbrev=0)
PREVIOUS_TAG=$(git describe --tags --abbrev=0 "$LATEST_TAG^" 2>/dev/null || git rev-list --max-parents=0 HEAD)

echo "🚀 Generating release assets for $LATEST_TAG (Changes since $PREVIOUS_TAG)..."

# 2. Extract Git data (excluding massive lockfiles)
COMMITS=$(git log "$PREVIOUS_TAG..$LATEST_TAG" --pretty=format:"* %s (%h)")
DIFFS=$(git diff "$PREVIOUS_TAG..$LATEST_TAG" -- ':!*-lock.json' ':!*.map')

# 3. Stage 1: Generate Markdown Release Notes
MD_PROMPT_FILE=$(mktemp)
cat <<EOF > "$MD_PROMPT_FILE"
You are a Lead Technical Writer. Translate these git commits and code diffs into clean, human-readable release notes.
Output ONLY standard Markdown grouping changes into: ### 🚀 Features, ### 🐛 Bug Fixes, and ### 🛠️ Under the Hood.
Focus on user-facing value.

### Commit Log
$COMMITS

### Code Diffs
$DIFFS
EOF

MD_OUTPUT="RELEASE_NOTES_${LATEST_TAG}.md"
echo "📝 Synthesizing diffs into Markdown..."
for i in {1..3}; do
  gemini-api generate -m gemini-3.5-flash "$MD_PROMPT_FILE" > "$MD_OUTPUT" && break || sleep 5
done

# 4. Stage 2: Generate the Dynamic HTML Dashboard
HTML_PROMPT_FILE=$(mktemp)
cat <<EOF > "$HTML_PROMPT_FILE"
You are an expert frontend developer. I am providing you with Markdown release notes. 
Convert them into a single-file, interactive HTML page.

Requirements:
- Use embedded CSS and JavaScript (no external dependencies).
- Include a sleek, modern UI with a dark mode toggle.
- Add interactive JavaScript filters so users can click to show/hide Features, Bugs, or Under the Hood items.
- Output ONLY valid HTML code starting with <!DOCTYPE html>. Do not wrap it in markdown codeblocks.

### Release Notes
$(cat "$MD_OUTPUT")
EOF

HTML_OUTPUT="release-${LATEST_TAG}.html"
echo "🌐 Generating dynamic HTML dashboard..."
for i in {1..3}; do
  gemini-api generate -m gemini-3.5-flash "$HTML_PROMPT_FILE" > "$HTML_OUTPUT" && break || sleep 5
done

# Clean up
rm "$MD_PROMPT_FILE" "$HTML_PROMPT_FILE"

echo "✅ Success! Assets created:"
echo "   - $MD_OUTPUT"
echo "   - $HTML_OUTPUT"