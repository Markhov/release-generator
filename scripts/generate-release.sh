#!/bin/bash
set -e

# 1. Identify Git tags
LATEST_TAG=$(git describe --tags --abbrev=0)
PREVIOUS_TAG=$(git describe --tags --abbrev=0 "$LATEST_TAG^" 2>/dev/null || git rev-list --max-parents=0 HEAD)

echo "🚀 Generating release assets for $LATEST_TAG (Changes since $PREVIOUS_TAG)..."

# 3. Stage 1: Generate Markdown Release Notes
MD_PROMPT_FILE=$(mktemp)
MD_BODY_FILE=$(mktemp)

cat <<EOF > "$MD_PROMPT_FILE"
### Commit Log
$COMMITS

### Code Diffs
$DIFFS
EOF

# Safely construct the JSON payload
jq -n \
  --arg prompt "$(cat "$MD_PROMPT_FILE")" \
  --arg sys "You are a Lead Technical Writer. Translate these git commits and code diffs into clean, human-readable release notes. Output ONLY standard Markdown grouping changes into: ### 🚀 Features, ### 🐛 Bug Fixes, and ### 🛠️ Under the Hood. Focus on user-facing value." \
  '{
    contents: [{ role: "user", parts: [{ text: $prompt }] }],
    system_instruction: { parts: [{ text: $sys }] },
    generation_config: { temperature: 0.1 }
  }' > "$MD_BODY_FILE"

MD_OUTPUT="RELEASE_NOTES_${LATEST_TAG}.md"

echo "📝 Synthesizing diffs into Markdown..."
for i in {1..5}; do
  # Note: We drop the positional argument and only pass the body flag
  if gemini-api generate -m gemini-3.5-flash-lite --body "@$MD_BODY_FILE" > "$MD_OUTPUT" && [ -s "$MD_OUTPUT" ]; then
    break
  fi
  echo "API busy. Retrying in 15 seconds (Attempt $i/5)..."
  sleep 15
  if [ "$i" -eq 5 ]; then
    echo "Error: Gemini API failed to generate Markdown after 5 attempts."
    exit 1
  fi
done

# 4. Stage 2: Generate the Dynamic HTML Dashboard
HTML_PROMPT_FILE=$(mktemp)
HTML_BODY_FILE=$(mktemp)

cat <<EOF > "$HTML_PROMPT_FILE"
### Release Notes
$(cat "$MD_OUTPUT")
EOF

# Safely construct the JSON payload
jq -n \
  --arg prompt "$(cat "$HTML_PROMPT_FILE")" \
  --arg sys "You are an expert frontend developer. Convert the provided Markdown release notes into a single-file, interactive HTML page. Requirements: Use embedded CSS/JS. Include a modern UI with a dark mode toggle. Add interactive filters for Features, Bugs, and Under the Hood. Output ONLY valid HTML code starting with <!DOCTYPE html>. Do not wrap it in markdown codeblocks." \
  '{
    contents: [{ role: "user", parts: [{ text: $prompt }] }],
    system_instruction: { parts: [{ text: $sys }] },
    generation_config: { temperature: 0.1 }
  }' > "$HTML_BODY_FILE"

HTML_OUTPUT="release-${LATEST_TAG}.html"

echo "🌐 Generating dynamic HTML dashboard..."
for i in {1..5}; do
  if gemini-api generate -m gemini-3.5-flash-lite --body "@$HTML_BODY_FILE" > "$HTML_OUTPUT" && [ -s "$HTML_OUTPUT" ]; then
    break
  fi
  echo "API busy. Retrying in 15 seconds (Attempt $i/5)..."
  sleep 15
  if [ "$i" -eq 5 ]; then
    echo "Error: Gemini API failed to generate HTML after 5 attempts."
    exit 1
  fi
done

# Clean up
rm "$MD_PROMPT_FILE" "$HTML_PROMPT_FILE" "$MD_BODY_FILE" "$HTML_BODY_FILE"

echo "✅ Success! Assets created:"
echo "   - $MD_OUTPUT"
echo "   - $HTML_OUTPUT"