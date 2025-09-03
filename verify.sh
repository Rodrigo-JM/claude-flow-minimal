#!/bin/bash

echo "=== FORK VERIFICATION ==="
echo ""

# Check file count
FILE_COUNT=$(find src -type f -name "*.js" | wc -l | tr -d ' ')
echo "Total source files: $FILE_COUNT (should be ~25-30)"

# Check for emojis
EMOJI_COUNT=$(grep -r "🎉\|💻\|✨\|👑\|🐝\|🧠" src/ 2>/dev/null | wc -l | tr -d ' ')
echo "Emoji occurrences: $EMOJI_COUNT (should be 0)"

# Check for problematic language
PROBLEM_COUNT=$(grep -r "Queen\|impressive\|amazing\|COLLECTIVE INTELLIGENCE" src/ 2>/dev/null | wc -l | tr -d ' ')
echo "Problematic language: $PROBLEM_COUNT (should be 0)"

# Check dependencies
DEP_COUNT=$(npm ls --depth=0 2>/dev/null | grep -c "├──\|└──")
echo "Dependencies: $DEP_COUNT (should be ~5-7)"

# Check database
if [ -f ".hive-mind/hive.db" ]; then
  TABLE_COUNT=$(sqlite3 .hive-mind/hive.db "SELECT COUNT(*) FROM sqlite_master WHERE type='table';" 2>/dev/null || echo "N/A")
  echo "Database tables: $TABLE_COUNT (check after init)"
else
  echo "Database: Not initialized yet"
fi

# Check MCP tool namespaces
MCP_COUNT=$(grep -c "mcp__ruv-swarm__" src/mcp/mcp-server.js 2>/dev/null || echo "0")
echo "Fixed MCP namespaces: $MCP_COUNT (should be 3+)"

echo ""
echo "=== VERIFICATION COMPLETE ==="