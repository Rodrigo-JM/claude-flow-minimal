# REVISED Minimal Claude-Flow Fork Plan

## Key Discovery: Agents ARE Essential!

The `.claude/agents/` directory contains agent definitions that get loaded dynamically when spawning tasks. These provide **necessary context** to Claude instances - not excessive roleplay, but practical role definitions with capabilities and guidelines.

## Revised Strategy: Keep Agents, Fix the Tone

### What Agents Actually Do:
1. **Define capabilities** (code_generation, testing, analysis, etc.)
2. **Provide role context** to spawned Claude instances
3. **Include practical guidelines** for task execution
4. **Enable extensibility** - you can add custom agents

### The Real Problem:
Not the agents themselves, but:
- The **Queen coordinator prompt** in `hive-mind.js`
- **Excessive emojis** in system messages
- **Grandiose language** about "collective intelligence"
- **Fake MCP tool references**

## Files to Keep (Revised)

### 1. Core MCP & Memory (~10 files)
```
src/mcp/
├── mcp-server.js           # FIX: tool namespaces
├── server.ts
├── tools.ts
└── index.ts

src/memory/
├── sqlite-store.js         # KEEP AS IS
├── enhanced-memory.js      # KEEP AS IS
├── fallback-store.js
└── sqlite-wrapper.js
```

### 2. Hive-Mind System (~8 files)
```
src/cli/simple-commands/
├── hive-mind.js            # FIX: Remove Queen language
└── hive-mind/
    ├── session-manager.js  # KEEP AS IS
    ├── core.js            # Minor fixes
    ├── memory.js          # KEEP AS IS
    ├── communication.js   # KEEP AS IS
    └── mcp-wrapper.js     # KEEP AS IS

src/hive-mind/
├── consensus.js           # EXCELLENT - KEEP AS IS!
└── types.ts
```

### 3. Agent System (NEW - KEEP!)
```
src/cli/simple-commands/init/
├── agent-copier.js        # KEEP - loads agents
└── agent-loader.js        # CREATE - dynamic loading

.claude/agents/            # MODIFY - make agents sober
├── core/                  # Essential agents
│   ├── coder.md          # Fix: Remove emojis
│   ├── tester.md         # Fix: Professional tone
│   ├── reviewer.md       # Fix: Humble language
│   ├── researcher.md
│   └── planner.md
└── specialized/          # Keep some specialized
    ├── backend-dev.md
    └── api-docs.md
```

### 4. Database & CLI (~6 files)
```
src/db/
└── hive-mind-schema.sql   # KEEP AS IS

src/cli/
├── simple-cli.js          # Simplify
├── node-compat.js
├── simple-commands/init/
│   └── index.js          # Keep agent copying
└── command-registry.js
```

## Agent Modifications

### Current Agent Format (Good Structure, Bad Tone):
```yaml
---
name: coder
type: developer
description: Implementation specialist for writing clean, efficient code
capabilities:
  - code_generation
  - refactoring
hooks:
  pre: echo "💻 Coder agent implementing: $TASK"  # Remove emoji
  post: echo "✨ Implementation complete"         # Remove celebration
---

# Code Implementation Agent

You are a senior software engineer...  # Keep professional context
```

### Fixed Agent Format:
```yaml
---
name: coder
type: developer
description: Code implementation agent
capabilities:
  - code_generation
  - refactoring
  - testing
priority: normal
---

# Code Implementation Agent

You are responsible for implementing code that meets specifications.

## Guidelines
1. Verify requirements before implementation
2. Write tests alongside code
3. Document your implementation decisions
4. Report issues if specifications are unclear
5. Confirm successful implementation with evidence

## Approach
- Focus on correctness over cleverness
- Prefer clarity over brevity
- Test your implementation
- Report both successes and failures
```

## What to Delete

### Definitely Remove:
```
src/agents/              # Old agent system
src/neural/              # Fake neural networks
src/enterprise/          # Overengineered
src/workflows/           # Unnecessary
src/ui/                  # Not needed for CLI
src/templates/           # Problematic prompts (except agents)
src/migration/
src/automation/
docs/
tests/
```

### Keep But Simplify:
- Remove **all emojis** from agent files
- Remove **"impressive/amazing"** language
- Remove **Queen/hierarchy** references
- Fix **MCP tool namespaces**

## Modified Execution Flow

### When Running `hive-mind spawn`:
1. Load agent definition from `.claude/agents/`
2. Build context prompt (WITHOUT Queen roleplay)
3. Spawn Claude instance with agent context
4. Agent uses MCP tools for coordination
5. Results stored in SQLite

### Agent Loading (Simplified):
```javascript
// agent-loader.js
async function loadAgent(agentName) {
  const agentPath = `.claude/agents/${category}/${agentName}.md`;
  const content = await fs.readFile(agentPath, 'utf8');
  
  // Parse YAML frontmatter
  const { data, content: prompt } = matter(content);
  
  return {
    name: data.name,
    type: data.type,
    capabilities: data.capabilities,
    prompt: prompt  // Professional context, not roleplay
  };
}
```

## Implementation Plan

### Phase 1: Fork & Clean
1. Fork repository
2. Delete unnecessary directories
3. Keep `.claude/agents/` structure

### Phase 2: Fix Agent Files
```bash
# Remove emojis from all agents
find .claude/agents -name "*.md" -exec sed -i 's/[🎉💻✨👑🐝🧠]//g' {} \;

# Fix each agent's tone manually
for agent in .claude/agents/core/*.md; do
  # Edit to remove:
  # - Celebration language
  # - "impressive/amazing" claims
  # - Overconfident assertions
done
```

### Phase 3: Fix Hive-Mind Prompt
```javascript
// In hive-mind.js
function generateCoordinatorPrompt(swarmId, objective, workers) {
  const agent = await loadAgent(workerType);
  
  return `${agent.prompt}

TASK: ${objective}
Session: ${swarmId}

Instructions:
1. Use MCP tools for shared memory
2. Verify outputs before claiming completion
3. Report issues accurately

Available tools:
- mcp__ruv-swarm__memory_usage
- mcp__ruv-swarm__agent_spawn`;
}
```

### Phase 4: Create Custom Agents
```markdown
# .claude/agents/custom/data-processor.md
---
name: data-processor
type: analyst
capabilities:
  - data_validation
  - transformation
  - reporting
---

# Data Processing Agent

Process and validate data according to specifications.

## Approach
1. Validate input format
2. Apply transformations
3. Verify output correctness
4. Generate summary report
```

## Benefits of This Approach

1. **Keeps extensibility** - Add custom agents easily
2. **Professional context** - Agents provide useful role definition
3. **No fake roleplay** - Just practical guidelines
4. **Working coordination** - SQLite + MCP tools function properly
5. **Sober execution** - Claude behaves professionally

## Testing

After modifications:
```bash
# Test agent loading
npx claude-flow hive-mind spawn "implement API" --agent coder

# Should see:
# - Agent loads without emojis
# - Professional task execution
# - Verification before completion claims
# - No Queen coordinator language
```

## Summary

The agents ARE necessary - they provide the context that tells Claude what role to play. The fix is not removing them but:
1. **Making them professional** (remove emojis, buzzwords)
2. **Adding verification focus** (check before claiming success)
3. **Keeping practical guidelines** (how to approach tasks)
4. **Enabling extensibility** (custom agents for your needs)

This gives you a working system where Claude instances get appropriate context without the problematic personality injection.