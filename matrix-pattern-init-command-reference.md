# Matrix Pattern Init Command - Implementation Reference

## Overview

This document provides implementation guidance for adding an `init` command to the matrix-pattern MCP server. The init command will create a wizard interface for users to select horizontals and set up the `.matrix_pattern` directory structure, similar to how `npx claude-flow@alpha init` works.

## Command Structure

### Usage
```bash
# Run init wizard
npx matrix-pattern init

# Non-interactive with defaults
npx matrix-pattern init --defaults

# Select specific horizontals
npx matrix-pattern init --horizontals api,schema,tests

# Skip MCP registration
npx matrix-pattern init --no-mcp
```

## Implementation Requirements

### 1. Add Init Command to Package.json

Update `matrix-mcp-server/package.json`:
```json
{
  "bin": {
    "matrix-pattern": "./src/cli.js"
  },
  "scripts": {
    "init": "node src/cli.js init"
  }
}
```

### 2. Create CLI Entry Point

Create `matrix-mcp-server/src/cli.js`:

```javascript
#!/usr/bin/env node

import { fileURLToPath } from 'url';
import { dirname, join } from 'path';
import { existsSync } from 'fs';
import { execSync } from 'child_process';
import process from 'process';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

// Parse command and arguments
const args = process.argv.slice(2);
const command = args[0];
const flags = {};

// Parse flags
for (let i = 1; i < args.length; i++) {
  if (args[i].startsWith('--')) {
    const flag = args[i].substring(2);
    if (args[i + 1] && !args[i + 1].startsWith('--')) {
      flags[flag] = args[i + 1];
      i++;
    } else {
      flags[flag] = true;
    }
  }
}

// Handle commands
async function main() {
  switch (command) {
    case 'init':
      const { initCommand } = await import('./commands/init.js');
      await initCommand(flags);
      break;
    case 'start':
    case undefined:
      // Start MCP server (default behavior)
      await import('./index.js');
      break;
    case 'help':
      showHelp();
      break;
    default:
      console.error(`Unknown command: ${command}`);
      showHelp();
      process.exit(1);
  }
}

function showHelp() {
  console.log(`
Matrix Pattern System CLI

Usage:
  matrix-pattern [command] [options]

Commands:
  init          Initialize matrix pattern structure
  start         Start MCP server (default)
  help          Show this help message

Init Options:
  --defaults              Use default horizontals
  --horizontals <list>    Comma-separated list of horizontals
  --no-mcp               Skip MCP registration
  --force                Overwrite existing files

Examples:
  matrix-pattern init
  matrix-pattern init --defaults
  matrix-pattern init --horizontals api,schema,tests
  `);
}

main().catch(error => {
  console.error('Error:', error.message);
  process.exit(1);
});
```

### 3. Implement Init Command

Create `matrix-mcp-server/src/commands/init.js`:

```javascript
import fs from 'fs-extra';
import path from 'path';
import { execSync } from 'child_process';
import readline from 'readline';

// Available horizontals with descriptions
const AVAILABLE_HORIZONTALS = {
  api: {
    name: 'API Endpoints',
    description: 'REST API endpoint specifications',
    defaultContent: '# API Specification\n\nDefine REST endpoints, request/response formats, and authentication.'
  },
  schema: {
    name: 'Database Schema',
    description: 'Database tables and type definitions',
    defaultContent: '# Schema Definition\n\nDefine database structures, relationships, and constraints.'
  },
  tests: {
    name: 'Testing Requirements',
    description: 'Unit, integration, and E2E test specifications',
    defaultContent: '# Testing Specification\n\nDefine test scenarios, coverage requirements, and validation rules.'
  },
  specs: {
    name: 'Feature Specifications',
    description: 'Business requirements and user stories',
    defaultContent: '# Feature Specification\n\nDocument business requirements, user stories, and acceptance criteria.'
  },
  frontend: {
    name: 'Frontend Structure',
    description: 'Client-side component architecture',
    defaultContent: '# Frontend Architecture\n\nDefine component hierarchy, state management, and UI patterns.'
  },
  backend: {
    name: 'Backend Architecture',
    description: 'Server-side architecture patterns',
    defaultContent: '# Backend Architecture\n\nDefine services, modules, and business logic organization.'
  },
  design: {
    name: 'Visual Design',
    description: 'UI/UX specifications and styling',
    defaultContent: '# Design Specification\n\nDocument visual design, UX patterns, and accessibility requirements.'
  },
  screens: {
    name: 'Screen Inventory',
    description: 'Application screens and navigation',
    defaultContent: '# Screen Inventory\n\nMap all application screens, routes, and navigation flows.'
  },
  mockups: {
    name: 'Interactive Mockups',
    description: 'Prototype implementations',
    defaultContent: '# Mockup Documentation\n\nDocument interactive prototypes and proof of concepts.'
  },
  gateways: {
    name: 'External Integrations',
    description: 'Third-party API integrations',
    defaultContent: '# Gateway Integrations\n\nDefine external service integrations and API gateways.'
  },
  ux: {
    name: 'User Experience',
    description: 'End-to-end user journey',
    defaultContent: '# UX Flow\n\nDocument complete user journeys and interaction patterns.'
  },
  issues: {
    name: 'Task Tracking',
    description: 'GitHub issues and project tasks',
    defaultContent: '# Implementation Tasks\n\nBreak down features into implementable GitHub issues.'
  },
  e2e_backend: {
    name: 'E2E Backend Tests',
    description: 'Comprehensive backend test specs',
    defaultContent: '# E2E Backend Tests\n\nDefine end-to-end backend test scenarios with TDD constraints.'
  },
  frontend_build_logs: {
    name: 'Frontend Build Logs',
    description: 'Frontend implementation tracking',
    defaultContent: '# Frontend Build Log\n\nTrack implementation decisions and progress.'
  },
  backend_build_logs: {
    name: 'Backend Build Logs',
    description: 'Backend implementation tracking',
    defaultContent: '# Backend Build Log\n\nTrack TDD progress and implementation decisions.'
  },
  compatibility: {
    name: 'Compatibility Tracking',
    description: 'Inter-vertical compatibility',
    defaultContent: '# Compatibility Matrix\n\nTrack dependencies and compatibility between verticals.'
  }
};

export async function initCommand(flags) {
  console.log('🎯 Matrix Pattern System - Initialization Wizard\n');
  
  // Check if already initialized
  const matrixDir = path.join(process.cwd(), '.matrix_pattern');
  if (existsSync(matrixDir) && !flags.force) {
    console.error('❌ Matrix pattern already initialized in this directory.');
    console.log('   Use --force to reinitialize.');
    process.exit(1);
  }
  
  // Select horizontals
  let selectedHorizontals;
  
  if (flags.defaults) {
    // Use default set
    selectedHorizontals = ['api', 'schema', 'tests', 'specs', 'frontend', 'backend'];
    console.log('📦 Using default horizontals:', selectedHorizontals.join(', '));
  } else if (flags.horizontals) {
    // Use specified horizontals
    selectedHorizontals = flags.horizontals.split(',').map(h => h.trim());
    console.log('📦 Using specified horizontals:', selectedHorizontals.join(', '));
  } else {
    // Interactive selection
    selectedHorizontals = await selectHorizontalsWizard();
  }
  
  // Validate selected horizontals
  const invalidHorizontals = selectedHorizontals.filter(h => !AVAILABLE_HORIZONTALS[h]);
  if (invalidHorizontals.length > 0) {
    console.error('❌ Invalid horizontals:', invalidHorizontals.join(', '));
    console.log('   Available:', Object.keys(AVAILABLE_HORIZONTALS).join(', '));
    process.exit(1);
  }
  
  // Create directory structure
  console.log('\n📁 Creating matrix pattern structure...');
  await createMatrixStructure(selectedHorizontals);
  
  // Register MCP server
  if (!flags['no-mcp']) {
    await registerMcpServer();
  }
  
  console.log('\n✅ Matrix pattern initialized successfully!');
  console.log('\n📋 Next steps:');
  console.log('   1. Review horizontal instructions in .matrix_pattern/metadata/horizontals/');
  console.log('   2. Create your first vertical with: matrix_create_cell');
  console.log('   3. Run sync operations with: matrix_sync_horizontal or matrix_sync_vertical');
}

async function selectHorizontalsWizard() {
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout
  });
  
  console.log('📋 Select horizontals to include:\n');
  
  // Display all available horizontals
  const horizontalKeys = Object.keys(AVAILABLE_HORIZONTALS);
  horizontalKeys.forEach((key, index) => {
    const horizontal = AVAILABLE_HORIZONTALS[key];
    console.log(`  ${index + 1}. ${key.padEnd(20)} - ${horizontal.description}`);
  });
  
  console.log('\n💡 Enter numbers separated by commas (e.g., 1,2,3,4) or "all" for all horizontals:');
  
  return new Promise((resolve) => {
    rl.question('> ', (answer) => {
      rl.close();
      
      if (answer.toLowerCase() === 'all') {
        resolve(horizontalKeys);
      } else {
        const indices = answer.split(',').map(n => parseInt(n.trim()) - 1);
        const selected = indices
          .filter(i => i >= 0 && i < horizontalKeys.length)
          .map(i => horizontalKeys[i]);
        
        if (selected.length === 0) {
          console.log('⚠️  No valid selections, using defaults');
          resolve(['api', 'schema', 'tests', 'specs']);
        } else {
          resolve(selected);
        }
      }
    });
  });
}

async function createMatrixStructure(horizontals) {
  const rootDir = path.join(process.cwd(), '.matrix_pattern');
  
  // Create base directories
  const dirs = [
    rootDir,
    path.join(rootDir, 'matrix'),
    path.join(rootDir, 'metadata'),
    path.join(rootDir, 'metadata', 'horizontals'),
    path.join(rootDir, 'metadata', 'sync-reports'),
    path.join(rootDir, 'metadata', 'sync-reports', 'horizontal'),
    path.join(rootDir, 'metadata', 'sync-reports', 'vertical')
  ];
  
  for (const dir of dirs) {
    await fs.ensureDir(dir);
    console.log(`  ✓ Created ${path.relative(process.cwd(), dir)}/`);
  }
  
  // Create horizontal instruction files
  for (const horizontal of horizontals) {
    const horizontalDir = path.join(rootDir, 'metadata', 'horizontals', horizontal);
    await fs.ensureDir(horizontalDir);
    
    const instructionsPath = path.join(horizontalDir, 'instructions.md');
    const instructions = generateHorizontalInstructions(horizontal);
    await fs.writeFile(instructionsPath, instructions);
    console.log(`  ✓ Created horizontal: ${horizontal}`);
  }
  
  // Create config.json
  const config = {
    version: '1.0.0',
    initialized: new Date().toISOString(),
    horizontals: horizontals,
    settings: {
      forwardOnly: true,
      autoSync: false,
      validateDependencies: true
    }
  };
  
  await fs.writeJson(path.join(rootDir, 'config.json'), config, { spaces: 2 });
  console.log('  ✓ Created config.json');
  
  // Create verticals registry
  await fs.writeJson(path.join(rootDir, 'metadata', 'verticals.json'), [], { spaces: 2 });
  console.log('  ✓ Created verticals registry');
  
  // Create README
  const readme = generateReadme(horizontals);
  await fs.writeFile(path.join(rootDir, 'README.md'), readme);
  console.log('  ✓ Created README.md');
}

function generateHorizontalInstructions(horizontal) {
  const info = AVAILABLE_HORIZONTALS[horizontal];
  
  return `# ${info.name} - Horizontal Instructions

## Purpose
${info.description}

## Content Requirements
${info.defaultContent}

## Validation Rules
- Content must be in valid markdown format
- Must follow the structure defined above
- Should be self-contained yet reference dependencies when needed

## Evolution Rules
- New features can extend this horizontal in later verticals
- Cannot modify existing content (forward-only constraint)
- Must maintain backward compatibility

## Dependencies
- Review related horizontals for consistency
- Ensure alignment with specs horizontal (if applicable)

## Quality Checklist
- [ ] Content is complete and comprehensive
- [ ] Follows markdown best practices
- [ ] References are accurate
- [ ] Evolution from previous verticals is clear
- [ ] No breaking changes introduced
`;
}

function generateReadme(horizontals) {
  return `# Matrix Pattern System

This directory contains the matrix pattern documentation for this project.

## Structure

- \`matrix/\` - Contains all matrix cells organized by vertical
- \`metadata/\` - Contains horizontal definitions and sync reports
- \`config.json\` - Matrix configuration

## Active Horizontals

${horizontals.map(h => `- **${h}**: ${AVAILABLE_HORIZONTALS[h].description}`).join('\n')}

## Usage

1. Create a new vertical (feature):
   \`\`\`
   matrix_create_cell --vertical feature1 --horizontal api --content "API spec content"
   \`\`\`

2. Perform horizontal sync:
   \`\`\`
   matrix_sync_horizontal --horizontal api
   \`\`\`

3. Perform vertical sync:
   \`\`\`
   matrix_sync_vertical --vertical feature1
   \`\`\`

## Forward-Only Constraint

Once a cell has content, it cannot be modified. This ensures historical integrity and prevents breaking changes.

## Generated: ${new Date().toISOString()}
`;
}

async function registerMcpServer() {
  console.log('\n🔌 Registering Matrix Pattern MCP server...');
  
  // Check if claude command exists
  try {
    execSync('which claude', { stdio: 'ignore' });
  } catch {
    console.log('⚠️  Claude Code CLI not found. Skipping MCP registration.');
    console.log('   Install with: npm install -g @anthropic-ai/claude-code');
    return;
  }
  
  // Get absolute path to the MCP server
  const serverPath = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../index.js');
  
  try {
    // Register the MCP server
    execSync(`claude mcp add matrix-pattern "node ${serverPath}"`, { 
      stdio: 'inherit' 
    });
    
    console.log('✅ MCP server registered successfully');
    console.log('   You can now use matrix pattern tools in Claude Code');
  } catch (error) {
    console.error('⚠️  Failed to register MCP server:', error.message);
    console.log('   You can register manually with:');
    console.log(`   claude mcp add matrix-pattern "node ${serverPath}"`);
  }
}
```

### 4. Update Main Index for CLI Compatibility

Update `matrix-mcp-server/src/index.js` to detect if running as MCP server or CLI:

```javascript
// At the top of index.js, add:
const isCliMode = process.argv.includes('--cli');

// At the bottom, modify startup:
if (!isCliMode) {
  // Only start MCP server if not in CLI mode
  const transport = new StdioServerTransport();
  await server.connect(transport);
  console.error('Matrix MCP Server started');
}

export { server };  // Export for CLI usage
```

## Testing the Init Command

### Test Script

Create `matrix-mcp-server/src/test/init.test.js`:

```javascript
import { test } from 'node:test';
import assert from 'node:assert';
import fs from 'fs-extra';
import path from 'path';
import { execSync } from 'child_process';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const testDir = path.join(__dirname, '.test-init');
const cliPath = path.join(__dirname, '../../src/cli.js');

test('Init command tests', async (t) => {
  // Setup
  await fs.ensureDir(testDir);
  process.chdir(testDir);
  
  await t.test('should create matrix structure with defaults', async () => {
    execSync(`node ${cliPath} init --defaults --no-mcp`, { stdio: 'pipe' });
    
    // Check directories exist
    assert.ok(await fs.pathExists('.matrix_pattern'));
    assert.ok(await fs.pathExists('.matrix_pattern/matrix'));
    assert.ok(await fs.pathExists('.matrix_pattern/metadata'));
    assert.ok(await fs.pathExists('.matrix_pattern/metadata/horizontals'));
    
    // Check config
    const config = await fs.readJson('.matrix_pattern/config.json');
    assert.ok(config.horizontals.includes('api'));
    assert.ok(config.horizontals.includes('schema'));
  });
  
  await t.test('should create horizontal instructions', async () => {
    const apiInstructions = path.join(
      '.matrix_pattern',
      'metadata',
      'horizontals',
      'api',
      'instructions.md'
    );
    
    assert.ok(await fs.pathExists(apiInstructions));
    const content = await fs.readFile(apiInstructions, 'utf-8');
    assert.ok(content.includes('# API Endpoints'));
  });
  
  await t.test('should prevent reinitialization without force', async () => {
    try {
      execSync(`node ${cliPath} init --defaults --no-mcp`, { stdio: 'pipe' });
      assert.fail('Should have thrown error');
    } catch (error) {
      assert.ok(error.message.includes('already initialized'));
    }
  });
  
  // Cleanup
  process.chdir(__dirname);
  await fs.remove(testDir);
});
```

## Integration with Claude MCP Config

After running `matrix-pattern init`, the user's `claude_mcp_config.json` should contain:

```json
{
  "mcpServers": {
    "matrix-pattern": {
      "command": "node",
      "args": ["/absolute/path/to/matrix-mcp-server/src/index.js"],
      "env": {}
    }
  }
}
```

## Development Checklist

- [ ] Create `src/cli.js` as main CLI entry point
- [ ] Implement `src/commands/init.js` with wizard logic
- [ ] Add readline-based horizontal selection
- [ ] Create directory structure generation
- [ ] Generate horizontal instruction files
- [ ] Create config.json and verticals.json
- [ ] Implement MCP server registration
- [ ] Add --defaults flag for non-interactive mode
- [ ] Add --horizontals flag for specific selection
- [ ] Add --no-mcp flag to skip registration
- [ ] Add --force flag to overwrite existing
- [ ] Write comprehensive tests
- [ ] Update package.json with bin entry
- [ ] Test with actual Claude Code installation

## Usage Examples

### Interactive Mode
```bash
$ npx matrix-pattern init
🎯 Matrix Pattern System - Initialization Wizard

📋 Select horizontals to include:

  1. api                  - REST API endpoint specifications
  2. schema               - Database tables and type definitions
  3. tests                - Unit, integration, and E2E test specifications
  4. specs                - Business requirements and user stories
  ...

💡 Enter numbers separated by commas (e.g., 1,2,3,4) or "all" for all horizontals:
> 1,2,3,4

📁 Creating matrix pattern structure...
  ✓ Created .matrix_pattern/
  ✓ Created .matrix_pattern/matrix/
  ...
  ✓ Created horizontal: api
  ✓ Created horizontal: schema
  ...

🔌 Registering Matrix Pattern MCP server...
✅ MCP server registered successfully

✅ Matrix pattern initialized successfully!
```

### Non-Interactive Mode
```bash
# Use defaults
$ npx matrix-pattern init --defaults

# Specify horizontals
$ npx matrix-pattern init --horizontals api,schema,tests,specs

# Skip MCP registration
$ npx matrix-pattern init --defaults --no-mcp

# Force reinitialize
$ npx matrix-pattern init --force
```

## Notes for Implementation

1. **Pattern Reference**: The init implementation follows Claude-Flow's pattern from `src/cli/simple-commands/init/index.js`
2. **Wizard Pattern**: Uses Node.js readline for interactive prompts (simpler than inquirer)
3. **MCP Registration**: Uses `execSync` to call `claude mcp add` command
4. **Directory Creation**: Uses fs-extra for robust directory operations
5. **Configuration**: Stores selected horizontals in config.json for reference
6. **Forward-Only**: The init creates the structure but doesn't create any cells

This implementation provides a clean, user-friendly way to initialize the matrix pattern system with selected horizontals, similar to how Claude-Flow's init command works.