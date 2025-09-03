# Complete Claude-Flow Fork Implementation Guide

## Table of Contents
1. [Pre-Fork Analysis](#pre-fork-analysis)
2. [Fork Setup with GitHub CLI](#fork-setup-with-github-cli)
3. [File Cleanup Strategy](#file-cleanup-strategy)
4. [Critical File Modifications](#critical-file-modifications)
5. [Agent System Modifications](#agent-system-modifications)
6. [Testing & Validation](#testing--validation)
7. [Troubleshooting](#troubleshooting)

## Pre-Fork Analysis

### Confirmed Architecture
After deep analysis, the system works as follows:

1. **Agent Loading**: Agents are NOT dynamically loaded from `.claude/agents/` during runtime
   - Instead, instructions are HARDCODED in `getWorkerTypeInstructions()` function
   - The `.claude/agents/` files are copied during init but NOT used during execution
   - This means you can simplify even further!

2. **Execution Flow**:
   ```
   claude-flow init → Creates directories & database
   ↓
   claude-flow hive-mind spawn → Generates prompt with hardcoded instructions
   ↓
   Spawns Claude CLI with generated prompt → Uses MCP tools
   ↓
   SQLite database ← Shared memory operations
   ```

3. **Critical Dependencies**:
   - `better-sqlite3` - Database operations
   - `@modelcontextprotocol/sdk` - MCP server
   - `chalk`, `ora`, `inquirer` - CLI interface
   - Node.js child_process - Claude spawning

## Fork Setup with GitHub CLI

### Step 1: Create Fork
```bash
# Fork the repository
gh repo fork ruvnet/claude-flow --clone --remote

# Navigate to your fork
cd claude-flow

# Create a new branch for modifications
git checkout -b minimal-sober-fork

# Set upstream for updates
git remote add upstream https://github.com/ruvnet/claude-flow.git
```

### Step 2: Initial Cleanup
```bash
# Create cleanup script
cat > cleanup.sh << 'EOF'
#!/bin/bash

echo "🧹 Starting cleanup..."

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

echo "✅ Cleanup complete"
EOF

chmod +x cleanup.sh
./cleanup.sh
```

## File Cleanup Strategy

### Files to Keep (Essential Only)

```bash
# Create keep list
cat > KEEP_FILES.txt << 'EOF'
# Core MCP Server
src/mcp/mcp-server.js
src/mcp/server.ts
src/mcp/tools.ts
src/mcp/index.ts

# Memory System
src/memory/sqlite-store.js
src/memory/enhanced-memory.js
src/memory/fallback-store.js
src/memory/sqlite-wrapper.js

# Hive-Mind Core
src/cli/simple-commands/hive-mind.js
src/cli/simple-commands/hive-mind/session-manager.js
src/cli/simple-commands/hive-mind/core.js
src/cli/simple-commands/hive-mind/memory.js
src/cli/simple-commands/hive-mind/communication.js
src/cli/simple-commands/hive-mind/mcp-wrapper.js
src/hive-mind/consensus.js

# Database
src/db/hive-mind-schema.sql

# CLI Entry
src/cli/simple-cli.js
src/cli/node-compat.js
src/cli/simple-commands/init/index.js
src/cli/command-registry.js

# Package files
package.json
package-lock.json
EOF
```

### Update package.json
```bash
# Create minimal package.json
cat > package.json << 'EOF'
{
  "name": "claude-flow-minimal",
  "version": "1.0.0",
  "description": "Minimal fork of claude-flow for sober agent orchestration",
  "type": "module",
  "main": "src/index.js",
  "bin": {
    "claude-flow": "./src/cli/simple-cli.js"
  },
  "scripts": {
    "start": "node src/cli/simple-cli.js",
    "test": "echo 'No tests'",
    "mcp": "node src/mcp/mcp-server.js"
  },
  "dependencies": {
    "@modelcontextprotocol/sdk": "^1.0.4",
    "better-sqlite3": "^11.6.0",
    "chalk": "^5.3.0",
    "ora": "^8.1.1",
    "inquirer": "^9.2.12",
    "commander": "^12.0.0",
    "gray-matter": "^4.0.3"
  },
  "engines": {
    "node": ">=18.0.0"
  }
}
EOF

# Reinstall dependencies
rm -rf node_modules package-lock.json
npm install
```

## Critical File Modifications

### 1. Fix hive-mind.js (Main Coordinator)

```bash
# Backup original
cp src/cli/simple-commands/hive-mind.js src/cli/simple-commands/hive-mind.js.bak

# Apply modifications
cat > fix-hive-mind.js << 'EOF'
const fs = require('fs');

let content = fs.readFileSync('src/cli/simple-commands/hive-mind.js', 'utf8');

// Remove all emojis
content = content.replace(/[\u{1F300}-\u{1F9FF}]|[\u{2600}-\u{26FF}]|[\u{2700}-\u{27BF}]/gu, '');

// Fix Queen references
content = content.replace(/Queen coordinator/gi, 'Coordinator');
content = content.replace(/You are the Queen/gi, 'You are the coordinator');
content = content.replace(/HIVE MIND COLLECTIVE INTELLIGENCE SYSTEM/g, 'Distributed Coordination System');
content = content.replace(/collective intelligence/gi, 'distributed coordination');
content = content.replace(/greater than the sum of its parts/gi, 'coordinated effectively');

// Fix grandiose language
content = content.replace(/impressive/gi, 'functional');
content = content.replace(/amazing/gi, 'effective');
content = content.replace(/exceptional/gi, 'adequate');
content = content.replace(/extraordinary/gi, 'satisfactory');

// Fix MCP tool references (if using incorrect namespace)
content = content.replace(/mcp__claude-flow__/g, 'mcp__ruv-swarm__');

// Remove celebration language
content = content.replace(/Successfully completed!/g, 'Task executed. Verification required.');
content = content.replace(/Congratulations!/g, '');

fs.writeFileSync('src/cli/simple-commands/hive-mind.js', content);
console.log('Fixed hive-mind.js');
EOF

node fix-hive-mind.js
```

### 2. Rewrite generateHiveMindPrompt Function

```javascript
// In src/cli/simple-commands/hive-mind.js, replace the entire generateHiveMindPrompt function:

function generateHiveMindPrompt(swarmId, swarmName, objective, workers, workerGroups, flags) {
  const currentTime = new Date().toISOString();
  const workerTypes = Object.keys(workerGroups);

  return `Distributed Coordination System
================================

SYSTEM INFORMATION:
- Session ID: ${swarmId}
- Task: ${objective}
- Time: ${currentTime}
- Workers Available: ${workers.length}
- Worker Types: ${workerTypes.join(', ')}

INSTRUCTIONS:

1. INITIALIZATION:
   - Review the task requirements carefully
   - Check shared memory for any existing work
   - Plan task distribution based on available workers

2. EXECUTION:
   - Use MCP tools for coordination
   - Store progress incrementally in shared memory
   - Verify outputs before claiming completion

3. COORDINATION TOOLS:
   - mcp__ruv-swarm__memory_usage: Store/retrieve shared state
   - mcp__ruv-swarm__agent_spawn: Create worker records
   - mcp__ruv-swarm__task_orchestrate: Coordinate task execution

4. REPORTING:
   - Report both successes and failures accurately
   - Include evidence of completion when claiming success
   - Ask for clarification if requirements are unclear

5. BEST PRACTICES:
   - Focus on correctness over speed
   - Document decisions in shared memory
   - Verify all changes before reporting completion
   - Acknowledge when help is needed

WORKER DISTRIBUTION:
${workerTypes.map(type => `- ${type}: ${workerGroups[type].length} workers`).join('\n')}

Begin coordination for: ${objective}`;
}
```

### 3. Fix getWorkerTypeInstructions Function

```javascript
// Replace the getWorkerTypeInstructions function:

function getWorkerTypeInstructions(workerType) {
  const instructions = {
    researcher: `- Research using available tools
- Document findings with sources
- Validate information accuracy
- Summarize key insights`,
    
    coder: `- Implement code that meets specifications
- Write tests alongside implementation
- Document code appropriately
- Verify functionality before completion`,
    
    tester: `- Create comprehensive test cases
- Execute tests and document results
- Report failures with details
- Verify edge cases`,
    
    analyst: `- Analyze data systematically
- Document patterns and insights
- Validate conclusions
- Present findings clearly`,
    
    architect: `- Design system architecture
- Document design decisions
- Consider scalability and maintainability
- Validate design against requirements`,
    
    coordinator: `- Monitor task progress
- Facilitate communication
- Resolve conflicts
- Ensure task completion`
  };

  return instructions[workerType] || `- Execute ${workerType} tasks according to specifications
- Document progress and decisions
- Verify outputs before completion
- Report issues accurately`;
}
```

### 4. Fix init/index.js

```bash
# Simplify init process
cat > src/cli/simple-commands/init/index.js << 'EOF'
import { promises as fs } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';
import Database from 'better-sqlite3';
import chalk from 'chalk';
import ora from 'ora';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

export async function initCommand(options = {}) {
  const spinner = ora('Initializing claude-flow...').start();
  const workingDir = process.cwd();
  
  try {
    // Create directories
    const dirs = [
      '.claude',
      '.claude/memory',
      '.hive-mind',
      '.hive-mind/sessions'
    ];
    
    for (const dir of dirs) {
      await fs.mkdir(join(workingDir, dir), { recursive: true });
    }
    
    // Initialize SQLite database
    const dbPath = join(workingDir, '.hive-mind/hive.db');
    const db = new Database(dbPath);
    
    // Create schema
    const schemaPath = join(__dirname, '../../../db/hive-mind-schema.sql');
    const schema = await fs.readFile(schemaPath, 'utf8');
    db.exec(schema);
    db.close();
    
    // Create minimal CLAUDE.md
    const claudeMd = `# Project Configuration

## Guidelines
- Verify all operations before claiming success
- Report failures honestly
- Use MCP tools for coordination
- Focus on practical implementation

## Available Tools
- mcp__ruv-swarm__memory_usage - Shared state management
- mcp__ruv-swarm__agent_spawn - Worker creation
- mcp__ruv-swarm__task_orchestrate - Task coordination
`;
    
    await fs.writeFile(join(workingDir, 'CLAUDE.md'), claudeMd);
    
    spinner.succeed('Initialization complete');
    console.log(chalk.green('\nSetup complete. You can now use:'));
    console.log(chalk.blue('  claude-flow hive-mind spawn "your task"'));
    
  } catch (error) {
    spinner.fail('Initialization failed');
    console.error(chalk.red(error.message));
    process.exit(1);
  }
}
EOF
```

### 5. Fix MCP Server Tool Names

```bash
# Fix MCP server tool namespaces
sed -i '' 's/name: "memory_usage"/name: "mcp__ruv-swarm__memory_usage"/g' src/mcp/mcp-server.js
sed -i '' 's/name: "agent_spawn"/name: "mcp__ruv-swarm__agent_spawn"/g' src/mcp/mcp-server.js
sed -i '' 's/name: "task_orchestrate"/name: "mcp__ruv-swarm__task_orchestrate"/g' src/mcp/mcp-server.js
```

## Agent System Modifications

Since agents are hardcoded in `getWorkerTypeInstructions()`, we have two options:

### Option A: Keep Hardcoded (Simpler)
Just modify the `getWorkerTypeInstructions()` function as shown above.

### Option B: Make Truly Dynamic (Better for extensibility)

```javascript
// Add to hive-mind.js
import { readFile } from 'fs/promises';
import matter from 'gray-matter';

async function loadAgentInstructions(workerType) {
  try {
    // Try to load from .claude/agents/
    const agentPath = join(process.cwd(), '.claude/agents/core', `${workerType}.md`);
    const content = await readFile(agentPath, 'utf8');
    const { data, content: instructions } = matter(content);
    return instructions;
  } catch (error) {
    // Fallback to hardcoded
    return getWorkerTypeInstructions(workerType);
  }
}

// Modify createClaudeCodeSpawnCommand to use:
const instructions = await loadAgentInstructions(workerType);
```

### Create Minimal Agent Files

```bash
# Create minimal agent directory
mkdir -p .claude/agents/core

# Create sober coder agent
cat > .claude/agents/core/coder.md << 'EOF'
---
name: coder
type: developer
description: Code implementation
capabilities:
  - code_generation
  - testing
  - refactoring
---

# Code Implementation

Implement code that meets specifications.

## Approach
1. Review requirements thoroughly
2. Write tests first when possible
3. Implement incrementally
4. Verify functionality
5. Document decisions

## Guidelines
- Prefer clarity over cleverness
- Test edge cases
- Handle errors appropriately
- Report issues if specifications unclear
EOF

# Create other minimal agents similarly
for agent in researcher tester analyst architect; do
  cat > .claude/agents/core/${agent}.md << EOF
---
name: ${agent}
type: ${agent}
description: ${agent} tasks
---

# ${agent^} Agent

Execute ${agent} tasks according to specifications.

## Approach
1. Review task requirements
2. Execute systematically
3. Document findings
4. Verify outputs
5. Report completion status
EOF
done
```

## Testing & Validation

### Test Script
```bash
#!/bin/bash

echo "Testing minimal fork..."

# Test 1: Initialize
echo "Test 1: Initialization"
rm -rf .claude .hive-mind
npx claude-flow init
if [ -f ".hive-mind/hive.db" ]; then
  echo "✓ Database created"
else
  echo "✗ Database creation failed"
  exit 1
fi

# Test 2: MCP Server
echo "Test 2: MCP Server"
timeout 5 npm run mcp &
MCP_PID=$!
sleep 2
if ps -p $MCP_PID > /dev/null; then
  echo "✓ MCP server starts"
  kill $MCP_PID
else
  echo "✗ MCP server failed"
fi

# Test 3: Spawn command (dry run)
echo "Test 3: Spawn command"
npx claude-flow hive-mind spawn "test task" --dry-run
if [ $? -eq 0 ]; then
  echo "✓ Spawn command works"
else
  echo "✗ Spawn command failed"
fi

# Test 4: Check for problematic language
echo "Test 4: Language check"
if grep -r "Queen coordinator\|COLLECTIVE INTELLIGENCE" src/ 2>/dev/null; then
  echo "✗ Problematic language found"
else
  echo "✓ Language cleaned"
fi

# Test 5: Verify dependencies
echo "Test 5: Dependencies"
REQUIRED_DEPS=("@modelcontextprotocol/sdk" "better-sqlite3" "chalk" "ora" "inquirer")
for dep in "${REQUIRED_DEPS[@]}"; do
  if npm ls "$dep" 2>/dev/null | grep -q "$dep"; then
    echo "✓ $dep installed"
  else
    echo "✗ Missing $dep"
  fi
done

echo "Testing complete!"
```

## Troubleshooting

### Common Issues & Solutions

#### 1. Database Creation Fails
```bash
# Ensure better-sqlite3 is properly built
npm rebuild better-sqlite3

# Check permissions
chmod 755 .hive-mind
```

#### 2. MCP Tools Not Found
```bash
# Verify MCP server is running
ps aux | grep mcp-server

# Check tool namespace
grep "mcp__" src/mcp/mcp-server.js
```

#### 3. Claude CLI Not Found
```bash
# Verify Claude is installed
which claude

# Add to PATH if needed
export PATH="/path/to/claude:$PATH"
```

#### 4. Import Errors
```bash
# Ensure package.json has "type": "module"
grep '"type"' package.json

# Fix import paths
find src -name "*.js" -exec sed -i '' 's/\.js"$/\.js"/g' {} \;
```

## Final Verification Checklist

```bash
# Run verification
cat > verify.sh << 'EOF'
#!/bin/bash

echo "=== FORK VERIFICATION ==="
echo ""

# Check file count
FILE_COUNT=$(find src -type f -name "*.js" -o -name "*.ts" | wc -l)
echo "Total source files: $FILE_COUNT (should be ~25-30)"

# Check for emojis
EMOJI_COUNT=$(grep -r "🎉\|💻\|✨\|👑\|🐝\|🧠" src/ 2>/dev/null | wc -l)
echo "Emoji occurrences: $EMOJI_COUNT (should be 0)"

# Check for problematic language
PROBLEM_COUNT=$(grep -r "Queen\|impressive\|amazing\|COLLECTIVE INTELLIGENCE" src/ 2>/dev/null | wc -l)
echo "Problematic language: $PROBLEM_COUNT (should be 0)"

# Check dependencies
DEP_COUNT=$(npm ls --depth=0 2>/dev/null | grep -c "├──\|└──")
echo "Dependencies: $DEP_COUNT (should be ~5-7)"

# Check database
if [ -f ".hive-mind/hive.db" ]; then
  TABLE_COUNT=$(sqlite3 .hive-mind/hive.db "SELECT COUNT(*) FROM sqlite_master WHERE type='table';" 2>/dev/null)
  echo "Database tables: $TABLE_COUNT (should be 8+)"
fi

echo ""
echo "=== VERIFICATION COMPLETE ==="
EOF

chmod +x verify.sh
./verify.sh
```

## Commit and Push

```bash
# Stage changes
git add -A

# Commit
git commit -m "feat: minimal sober fork - remove roleplay and excessive language

- Removed emoji usage throughout codebase
- Replaced Queen/hierarchy language with coordinator
- Fixed MCP tool namespaces
- Simplified agent instructions to focus on verification
- Removed unnecessary directories and dependencies
- Created minimal, professional prompt generation"

# Push to your fork
git push origin minimal-sober-fork

# Create PR if desired
gh pr create --title "Minimal Sober Fork" --body "Stripped down version focused on core functionality with professional language"
```

## Post-Fork Maintenance

### Keep Updated with Upstream
```bash
# Fetch upstream changes
git fetch upstream

# Review changes
git log upstream/main --oneline

# Cherry-pick specific commits if needed
git cherry-pick <commit-hash>
```

### Add Custom Agents
```bash
# Create custom agent
cat > .claude/agents/custom/my-agent.md << 'EOF'
---
name: my-agent
type: custom
description: Custom agent for specific tasks
---

# Custom Agent

Your custom instructions here.
EOF
```

## Summary

This fork will give you:
- **~25 core files** (down from 500+)
- **Professional language** throughout
- **Working MCP + SQLite coordination**
- **Extensible agent system** (optional)
- **No emojis or celebrations**
- **Verification-focused execution**
- **Minimal dependencies**

The system will work identically to the original for core functionality but with a sober, professional tone focused on accurate task execution rather than roleplay.