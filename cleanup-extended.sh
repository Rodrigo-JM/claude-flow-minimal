#!/bin/bash

echo "Extended cleanup..."

# Remove most CLI commands, keeping only essential ones
FILES_TO_KEEP=(
  "hive-mind.js"
  "init.js"
)

# Remove all other command files
for file in src/cli/simple-commands/*.js; do
  basename_file=$(basename "$file")
  keep=false
  for keeper in "${FILES_TO_KEEP[@]}"; do
    if [ "$basename_file" = "$keeper" ]; then
      keep=true
      break
    fi
  done
  if [ "$keep" = false ]; then
    echo "Removing $file..."
    rm -f "$file"
  fi
done

# Remove unnecessary CLI subdirectories but keep hive-mind and init
find src/cli/simple-commands -type d -not -name "hive-mind" -not -name "init" -not -path "src/cli/simple-commands" -exec rm -rf {} + 2>/dev/null

# Remove other unnecessary directories
rm -rf src/monitoring
rm -rf src/integrations
rm -rf src/analytics
rm -rf src/consensus
rm -rf src/docker
rm -rf src/generators
rm -rf src/ml
rm -rf src/observability
rm -rf src/orchestration
rm -rf src/performance
rm -rf src/security
rm -rf src/tasks
rm -rf src/topology
rm -rf src/utils/ui
rm -rf src/visualization
rm -rf src/__tests__

# Clean up scripts except essential ones
cd scripts
SCRIPTS_TO_KEEP=(
  "update-bin-version.js"
  "install-arm64.js"
)
for file in *.js *.sh; do
  keep=false
  for keeper in "${SCRIPTS_TO_KEEP[@]}"; do
    if [ "$file" = "$keeper" ]; then
      keep=true
      break
    fi
  done
  if [ "$keep" = false ] && [ -f "$file" ]; then
    echo "Removing scripts/$file..."
    rm -f "$file"
  fi
done
cd ..

echo "Extended cleanup complete"