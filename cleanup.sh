#!/bin/bash

echo "Starting cleanup..."

# Remove unnecessary directories
DIRS_TO_DELETE=(
  "src/agents"
  "src/neural"
  "src/enterprise"
  "src/workflows"
  "src/ui"
  "src/templates"
  "src/migration"
  "src/automation"
  "src/verification"
  "src/tests"
  "src/cli/simple-commands/sparc-modes"
  "docs"
  "benchmark"
  "archive"
  ".github/workflows"
)

for dir in "${DIRS_TO_DELETE[@]}"; do
  if [ -d "$dir" ]; then
    echo "Removing $dir..."
    rm -rf "$dir"
  fi
done

# Remove specific problematic files
FILES_TO_DELETE=(
  "src/cli/simple-commands/hive-mind-wizard.js"
  "src/cli/simple-commands/sparc.js"
  "src/cli/simple-commands/workflow.js"
  "src/cli/simple-commands/enterprise.js"
)

for file in "${FILES_TO_DELETE[@]}"; do
  if [ -f "$file" ]; then
    echo "Removing $file..."
    rm -f "$file"
  fi
done

echo "Cleanup complete"