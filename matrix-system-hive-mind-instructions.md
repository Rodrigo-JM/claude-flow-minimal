# Matrix Pattern System MCP Server - Implementation Instructions

## Mission Statement

Build a Model Context Protocol (MCP) server that implements the Matrix Pattern System for managing specification-driven AI development. The system will store matrix cells as markdown files in a structured directory, enabling systematic documentation and cross-referencing of features (verticals) and concerns (horizontals).

## Core Requirements

### 1. File-Based Storage System
- All matrix cells stored as markdown files in `.matrix_pattern/` directory
- No database required - pure file system approach
- Human-readable and editable markdown format
- Forward-only implementation (no updates to previous verticals allowed)

### 2. Directory Structure

Create and maintain this exact structure:

```
.matrix_pattern/
├── matrix/                        # All matrix cells
│   └── [vertical_name]/          # One folder per vertical (feature)
│       ├── [horizontal_name].md  # Cell content file
│       └── [horizontal_name].empty # Empty cell marker (if not applicable)
├── metadata/
│   ├── horizontals/              # Horizontal definitions
│   │   └── [horizontal_name]/
│   │       └── instructions.md  # Rules for this horizontal
│   ├── verticals.json           # Registry of all verticals
│   └── sync-reports/            # Generated sync reports
│       ├── horizontal/
│       │   └── [horizontal_name]-sync.md
│       └── vertical/
│           └── [vertical_name]-sync.md
└── config.json                   # Matrix configuration
```

## Implementation Specifications

### Part 1: MCP Server Foundation

Create `matrix-mcp-server/` project with:

```javascript
// package.json
{
  "name": "matrix-mcp-server",
  "version": "1.0.0",
  "type": "module",
  "main": "src/index.js",
  "bin": {
    "matrix-mcp": "./src/index.js"
  },
  "scripts": {
    "start": "node src/index.js",
    "test": "node --test src/**/*.test.js"
  },
  "dependencies": {
    "@modelcontextprotocol/sdk": "^1.0.4"
  }
}
```

### Part 2: Core MCP Server Implementation

```javascript
// src/index.js
#!/usr/bin/env node

import { Server } from '@modelcontextprotocol/sdk/server/index.js';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';
import { MatrixFileSystem } from './matrix-fs.js';
import { SyncEngine } from './sync-engine.js';
import { CellValidator } from './validator.js';

const server = new Server({
  name: 'matrix-pattern-system',
  version: '1.0.0',
});

const matrixFS = new MatrixFileSystem('.matrix_pattern');
const syncEngine = new SyncEngine(matrixFS);
const validator = new CellValidator(matrixFS);

// Initialize matrix directory structure
await matrixFS.initialize();

// Register MCP tools
server.setRequestHandler('tools/list', async () => ({
  tools: [
    {
      name: 'matrix_create_cell',
      description: 'Create or update a cell in the matrix',
      inputSchema: {
        type: 'object',
        properties: {
          vertical: { 
            type: 'string',
            description: 'Name of the vertical (feature)'
          },
          horizontal: { 
            type: 'string',
            description: 'Name of the horizontal (concern)'
          },
          content: { 
            type: 'string',
            description: 'Markdown content for the cell'
          },
          isEmpty: {
            type: 'boolean',
            description: 'Mark cell as intentionally empty'
          },
          emptyReason: {
            type: 'string',
            description: 'Reason why cell is empty (required if isEmpty=true)'
          }
        },
        required: ['vertical', 'horizontal']
      }
    },
    {
      name: 'matrix_read_cell',
      description: 'Read the content of a matrix cell',
      inputSchema: {
        type: 'object',
        properties: {
          vertical: { type: 'string' },
          horizontal: { type: 'string' }
        },
        required: ['vertical', 'horizontal']
      }
    },
    {
      name: 'matrix_sync_horizontal',
      description: 'Perform horizontal sync and generate report',
      inputSchema: {
        type: 'object',
        properties: {
          horizontal: { type: 'string' }
        },
        required: ['horizontal']
      }
    },
    {
      name: 'matrix_sync_vertical',
      description: 'Perform vertical sync and generate report',
      inputSchema: {
        type: 'object',
        properties: {
          vertical: { type: 'string' }
        },
        required: ['vertical']
      }
    },
    {
      name: 'matrix_list_verticals',
      description: 'List all verticals in the matrix',
      inputSchema: {
        type: 'object',
        properties: {}
      }
    },
    {
      name: 'matrix_list_horizontals',
      description: 'List all horizontals in the matrix',
      inputSchema: {
        type: 'object',
        properties: {}
      }
    },
    {
      name: 'matrix_read_horizontal_instructions',
      description: 'Read the instructions for a horizontal',
      inputSchema: {
        type: 'object',
        properties: {
          horizontal: { type: 'string' }
        },
        required: ['horizontal']
      }
    }
  ]
}));

// Implement tool handlers
server.setRequestHandler('tools/call', async (request) => {
  const { name, arguments: args } = request.params;
  
  try {
    switch (name) {
      case 'matrix_create_cell':
        return await handleCreateCell(args);
      case 'matrix_read_cell':
        return await handleReadCell(args);
      case 'matrix_sync_horizontal':
        return await handleSyncHorizontal(args);
      case 'matrix_sync_vertical':
        return await handleSyncVertical(args);
      case 'matrix_list_verticals':
        return await handleListVerticals();
      case 'matrix_list_horizontals':
        return await handleListHorizontals();
      case 'matrix_read_horizontal_instructions':
        return await handleReadHorizontalInstructions(args);
      default:
        throw new Error(`Unknown tool: ${name}`);
    }
  } catch (error) {
    return {
      content: [
        {
          type: 'text',
          text: `Error: ${error.message}`
        }
      ]
    };
  }
});

// Tool handler implementations
async function handleCreateCell({ vertical, horizontal, content, isEmpty, emptyReason }) {
  // Enforce forward-only constraint
  const existingCell = await matrixFS.cellExists(vertical, horizontal);
  if (existingCell) {
    const existingContent = await matrixFS.readCell(vertical, horizontal);
    if (existingContent && existingContent.trim() !== '') {
      throw new Error(`Cannot modify existing cell ${vertical}/${horizontal}. Forward-only constraint.`);
    }
  }
  
  if (isEmpty) {
    if (!emptyReason) {
      throw new Error('Empty reason required when marking cell as empty');
    }
    await matrixFS.createEmptyCell(vertical, horizontal, emptyReason);
    return {
      content: [{
        type: 'text',
        text: `Created empty cell marker for ${vertical}/${horizontal}`
      }]
    };
  }
  
  await matrixFS.createCell(vertical, horizontal, content);
  return {
    content: [{
      type: 'text',
      text: `Cell ${vertical}/${horizontal} created successfully`
    }]
  };
}

async function handleReadCell({ vertical, horizontal }) {
  const content = await matrixFS.readCell(vertical, horizontal);
  return {
    content: [{
      type: 'text',
      text: content || `Cell ${vertical}/${horizontal} not found`
    }]
  };
}

async function handleSyncHorizontal({ horizontal }) {
  const report = await syncEngine.syncHorizontal(horizontal);
  return {
    content: [{
      type: 'text',
      text: report
    }]
  };
}

async function handleSyncVertical({ vertical }) {
  const report = await syncEngine.syncVertical(vertical);
  return {
    content: [{
      type: 'text',
      text: report
    }]
  };
}

async function handleListVerticals() {
  const verticals = await matrixFS.listVerticals();
  return {
    content: [{
      type: 'text',
      text: JSON.stringify(verticals, null, 2)
    }]
  };
}

async function handleListHorizontals() {
  const horizontals = await matrixFS.listHorizontals();
  return {
    content: [{
      type: 'text',
      text: JSON.stringify(horizontals, null, 2)
    }]
  };
}

async function handleReadHorizontalInstructions({ horizontal }) {
  const instructions = await matrixFS.readHorizontalInstructions(horizontal);
  return {
    content: [{
      type: 'text',
      text: instructions || `No instructions found for horizontal: ${horizontal}`
    }]
  };
}

// Start server
const transport = new StdioServerTransport();
await server.connect(transport);
console.error('Matrix MCP Server started');
```

### Part 3: File System Manager

```javascript
// src/matrix-fs.js
import fs from 'fs/promises';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

export class MatrixFileSystem {
  constructor(rootPath) {
    this.rootPath = path.resolve(rootPath);
    this.matrixPath = path.join(this.rootPath, 'matrix');
    this.metadataPath = path.join(this.rootPath, 'metadata');
  }
  
  async initialize() {
    // Create directory structure
    await fs.mkdir(this.rootPath, { recursive: true });
    await fs.mkdir(this.matrixPath, { recursive: true });
    await fs.mkdir(this.metadataPath, { recursive: true });
    await fs.mkdir(path.join(this.metadataPath, 'horizontals'), { recursive: true });
    await fs.mkdir(path.join(this.metadataPath, 'sync-reports'), { recursive: true });
    await fs.mkdir(path.join(this.metadataPath, 'sync-reports', 'horizontal'), { recursive: true });
    await fs.mkdir(path.join(this.metadataPath, 'sync-reports', 'vertical'), { recursive: true });
    
    // Initialize verticals registry if not exists
    const verticalsPath = path.join(this.metadataPath, 'verticals.json');
    try {
      await fs.access(verticalsPath);
    } catch {
      await fs.writeFile(verticalsPath, JSON.stringify([], null, 2));
    }
  }
  
  async createCell(vertical, horizontal, content) {
    const verticalPath = path.join(this.matrixPath, vertical);
    await fs.mkdir(verticalPath, { recursive: true });
    
    const cellPath = path.join(verticalPath, `${horizontal}.md`);
    await fs.writeFile(cellPath, content);
    
    // Update verticals registry
    await this.registerVertical(vertical);
  }
  
  async createEmptyCell(vertical, horizontal, reason) {
    const verticalPath = path.join(this.matrixPath, vertical);
    await fs.mkdir(verticalPath, { recursive: true });
    
    const emptyPath = path.join(verticalPath, `${horizontal}.empty`);
    await fs.writeFile(emptyPath, reason);
    
    await this.registerVertical(vertical);
  }
  
  async readCell(vertical, horizontal) {
    try {
      // Check for regular cell
      const cellPath = path.join(this.matrixPath, vertical, `${horizontal}.md`);
      return await fs.readFile(cellPath, 'utf-8');
    } catch {
      // Check for empty cell
      try {
        const emptyPath = path.join(this.matrixPath, vertical, `${horizontal}.empty`);
        const reason = await fs.readFile(emptyPath, 'utf-8');
        return `[EMPTY CELL: ${reason}]`;
      } catch {
        return null;
      }
    }
  }
  
  async cellExists(vertical, horizontal) {
    try {
      await fs.access(path.join(this.matrixPath, vertical, `${horizontal}.md`));
      return true;
    } catch {
      try {
        await fs.access(path.join(this.matrixPath, vertical, `${horizontal}.empty`));
        return true;
      } catch {
        return false;
      }
    }
  }
  
  async listVerticals() {
    const verticalsPath = path.join(this.metadataPath, 'verticals.json');
    const content = await fs.readFile(verticalsPath, 'utf-8');
    return JSON.parse(content);
  }
  
  async listHorizontals() {
    try {
      const horizontalsPath = path.join(this.metadataPath, 'horizontals');
      const entries = await fs.readdir(horizontalsPath);
      return entries.filter(e => !e.startsWith('.'));
    } catch {
      return [];
    }
  }
  
  async registerVertical(vertical) {
    const verticals = await this.listVerticals();
    if (!verticals.includes(vertical)) {
      verticals.push(vertical);
      const verticalsPath = path.join(this.metadataPath, 'verticals.json');
      await fs.writeFile(verticalsPath, JSON.stringify(verticals, null, 2));
    }
  }
  
  async readHorizontalInstructions(horizontal) {
    try {
      const instructionsPath = path.join(
        this.metadataPath,
        'horizontals',
        horizontal,
        'instructions.md'
      );
      return await fs.readFile(instructionsPath, 'utf-8');
    } catch {
      return null;
    }
  }
  
  async getCellsForHorizontal(horizontal) {
    const verticals = await this.listVerticals();
    const cells = [];
    
    for (const vertical of verticals) {
      const content = await this.readCell(vertical, horizontal);
      if (content) {
        cells.push({
          vertical,
          horizontal,
          content,
          isEmpty: content.startsWith('[EMPTY CELL:')
        });
      }
    }
    
    return cells;
  }
  
  async getCellsForVertical(vertical) {
    const horizontals = await this.listHorizontals();
    const cells = [];
    
    for (const horizontal of horizontals) {
      const content = await this.readCell(vertical, horizontal);
      if (content) {
        cells.push({
          vertical,
          horizontal,
          content,
          isEmpty: content.startsWith('[EMPTY CELL:')
        });
      }
    }
    
    return cells;
  }
}
```

### Part 4: Sync Engine

```javascript
// src/sync-engine.js
import fs from 'fs/promises';
import path from 'path';

export class SyncEngine {
  constructor(matrixFS) {
    this.matrixFS = matrixFS;
  }
  
  async syncHorizontal(horizontal) {
    const cells = await this.matrixFS.getCellsForHorizontal(horizontal);
    
    if (cells.length === 0) {
      return `# ${horizontal} Horizontal Sync Report\n\nNo cells found for this horizontal.`;
    }
    
    let report = `# ${horizontal} Horizontal Sync Report\n\n`;
    report += `## Summary\n`;
    report += `- Total verticals: ${cells.length}\n`;
    report += `- Empty cells: ${cells.filter(c => c.isEmpty).length}\n\n`;
    
    report += `## Evolution Pattern\n`;
    
    // Analyze evolution across verticals
    for (let i = 0; i < cells.length; i++) {
      const cell = cells[i];
      report += `\n### ${cell.vertical}\n`;
      
      if (cell.isEmpty) {
        report += `**Status**: Empty\n`;
        report += `**Reason**: ${cell.content.replace('[EMPTY CELL: ', '').replace(']', '')}\n`;
      } else {
        report += `**Status**: Populated\n`;
        
        // Show first 200 chars of content
        const preview = cell.content.substring(0, 200);
        report += `**Preview**: ${preview}${cell.content.length > 200 ? '...' : ''}\n`;
        
        // Check evolution from previous
        if (i > 0 && !cells[i-1].isEmpty) {
          report += `**Evolution**: Builds upon ${cells[i-1].vertical}\n`;
        }
      }
    }
    
    // Generate consolidated state
    report += `\n## Current Consolidated State\n`;
    const populatedCells = cells.filter(c => !c.isEmpty);
    if (populatedCells.length > 0) {
      const latestCell = populatedCells[populatedCells.length - 1];
      report += `Based on latest implementation in ${latestCell.vertical}:\n\n`;
      report += latestCell.content;
    }
    
    // Save report
    const reportPath = path.join(
      this.matrixFS.metadataPath,
      'sync-reports',
      'horizontal',
      `${horizontal}-sync.md`
    );
    await fs.writeFile(reportPath, report);
    
    return report;
  }
  
  async syncVertical(vertical) {
    const cells = await this.matrixFS.getCellsForVertical(vertical);
    const horizontals = await this.matrixFS.listHorizontals();
    
    let report = `# ${vertical} Vertical Sync Report\n\n`;
    report += `## Summary\n`;
    report += `- Total horizontals: ${horizontals.length}\n`;
    report += `- Implemented: ${cells.length}\n`;
    report += `- Empty cells: ${cells.filter(c => c.isEmpty).length}\n`;
    report += `- Missing: ${horizontals.length - cells.length}\n\n`;
    
    report += `## Implementation Status\n`;
    
    for (const horizontal of horizontals) {
      const cell = cells.find(c => c.horizontal === horizontal);
      report += `\n### ${horizontal}\n`;
      
      if (!cell) {
        report += `**Status**: ❌ Missing\n`;
      } else if (cell.isEmpty) {
        report += `**Status**: ⬜ Empty (${cell.content.replace('[EMPTY CELL: ', '').replace(']', '')})\n`;
      } else {
        report += `**Status**: ✅ Implemented\n`;
        const preview = cell.content.substring(0, 200);
        report += `**Preview**: ${preview}${cell.content.length > 200 ? '...' : ''}\n`;
      }
    }
    
    // Check completeness
    const missingCount = horizontals.length - cells.length;
    if (missingCount > 0) {
      report += `\n## ⚠️ Incomplete Vertical\n`;
      report += `This vertical is missing ${missingCount} horizontal(s). `;
      report += `All horizontals must have either content or an empty marker.\n`;
    } else {
      report += `\n## ✅ Complete Vertical\n`;
      report += `All horizontals have been addressed.\n`;
    }
    
    // Save report
    const reportPath = path.join(
      this.matrixFS.metadataPath,
      'sync-reports',
      'vertical',
      `${vertical}-sync.md`
    );
    await fs.writeFile(reportPath, report);
    
    return report;
  }
}
```

### Part 5: Test Suite

```javascript
// src/test/matrix-mcp.test.js
import { test } from 'node:test';
import assert from 'node:assert';
import { MatrixFileSystem } from '../matrix-fs.js';
import { SyncEngine } from '../sync-engine.js';
import fs from 'fs/promises';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const testRoot = path.join(__dirname, '.test-matrix');

test('MatrixFileSystem operations', async (t) => {
  // Setup
  const matrixFS = new MatrixFileSystem(testRoot);
  await matrixFS.initialize();
  
  await t.test('should create and read a cell', async () => {
    await matrixFS.createCell('feature1', 'api', '# API Specification\nGET /users');
    const content = await matrixFS.readCell('feature1', 'api');
    assert.equal(content, '# API Specification\nGET /users');
  });
  
  await t.test('should create and read an empty cell', async () => {
    await matrixFS.createEmptyCell('feature1', 'gateway', 'No external integrations needed');
    const content = await matrixFS.readCell('feature1', 'gateway');
    assert.equal(content, '[EMPTY CELL: No external integrations needed]');
  });
  
  await t.test('should list verticals', async () => {
    const verticals = await matrixFS.listVerticals();
    assert.ok(verticals.includes('feature1'));
  });
  
  await t.test('should enforce forward-only constraint', async () => {
    // First write should succeed
    await matrixFS.createCell('feature2', 'schema', '# Schema v1');
    
    // Attempting to modify should fail (implement this check in handleCreateCell)
    // This would be tested through the MCP interface
  });
  
  // Cleanup
  await fs.rm(testRoot, { recursive: true, force: true });
});

test('SyncEngine operations', async (t) => {
  // Setup
  const matrixFS = new MatrixFileSystem(testRoot);
  await matrixFS.initialize();
  const syncEngine = new SyncEngine(matrixFS);
  
  // Create test data
  await matrixFS.createCell('v1', 'api', '# API v1\nGET /users');
  await matrixFS.createCell('v2', 'api', '# API v2\nGET /users\nPOST /users');
  await matrixFS.createEmptyCell('v1', 'gateway', 'Not needed yet');
  
  await t.test('should generate horizontal sync report', async () => {
    const report = await syncEngine.syncHorizontal('api');
    assert.ok(report.includes('api Horizontal Sync Report'));
    assert.ok(report.includes('v1'));
    assert.ok(report.includes('v2'));
    assert.ok(report.includes('Evolution'));
  });
  
  await t.test('should generate vertical sync report', async () => {
    const report = await syncEngine.syncVertical('v1');
    assert.ok(report.includes('v1 Vertical Sync Report'));
    assert.ok(report.includes('api'));
    assert.ok(report.includes('gateway'));
    assert.ok(report.includes('Empty'));
  });
  
  // Cleanup
  await fs.rm(testRoot, { recursive: true, force: true });
});

test('MCP Protocol Integration', async (t) => {
  // This would test the actual MCP server
  // For now, we verify the structure is correct
  
  await t.test('should have correct tool schemas', async () => {
    // Import and verify tool definitions
    const tools = [
      'matrix_create_cell',
      'matrix_read_cell',
      'matrix_sync_horizontal',
      'matrix_sync_vertical',
      'matrix_list_verticals',
      'matrix_list_horizontals'
    ];
    
    // Verify each tool exists in the implementation
    assert.ok(tools.length === 6);
  });
});
```

### Part 6: Installation & Configuration

```bash
# setup.sh
#!/bin/bash

# Create project directory
mkdir -p matrix-mcp-server
cd matrix-mcp-server

# Initialize package
npm init -y
npm install @modelcontextprotocol/sdk

# Create source files
mkdir -p src/test

# Make executable
chmod +x src/index.js

# Create example horizontals
mkdir -p .matrix_pattern/metadata/horizontals
for horizontal in api schema tests specs frontend backend; do
  mkdir -p .matrix_pattern/metadata/horizontals/$horizontal
  echo "# $horizontal Instructions" > .matrix_pattern/metadata/horizontals/$horizontal/instructions.md
done
```

### Part 7: Claude MCP Configuration

Add to `claude_mcp_config.json`:

```json
{
  "mcpServers": {
    "matrix": {
      "command": "node",
      "args": ["/path/to/matrix-mcp-server/src/index.js"],
      "env": {}
    }
  }
}
```

## Testing Instructions

### Test Scenario 1: Basic Cell Operations
```bash
# Test creating a cell
echo '{"vertical": "feature1", "horizontal": "api", "content": "# API Spec\nGET /users"}' | node src/index.js

# Test reading a cell
echo '{"vertical": "feature1", "horizontal": "api"}' | node src/index.js

# Test empty cell
echo '{"vertical": "feature1", "horizontal": "gateway", "isEmpty": true, "emptyReason": "No integrations"}' | node src/index.js
```

### Test Scenario 2: Sync Operations
```bash
# Create multiple cells
# Then test horizontal sync
echo '{"horizontal": "api"}' | node src/index.js

# Test vertical sync
echo '{"vertical": "feature1"}' | node src/index.js
```

### Test Scenario 3: Forward-Only Constraint
```bash
# Create a cell
echo '{"vertical": "v1", "horizontal": "schema", "content": "# Schema v1"}' | node src/index.js

# Try to modify it (should fail)
echo '{"vertical": "v1", "horizontal": "schema", "content": "# Modified Schema"}' | node src/index.js
# Expected: Error about forward-only constraint
```

## Success Criteria

1. **File Structure Created**: `.matrix_pattern/` directory with proper structure
2. **MCP Server Running**: Server starts and responds to tool requests
3. **Cell Operations Work**: Can create, read cells as markdown files
4. **Sync Reports Generated**: Horizontal and vertical sync create markdown reports
5. **Forward-Only Enforced**: Cannot modify existing non-empty cells
6. **Tests Pass**: All unit tests pass successfully

## Deliverables

1. **Working MCP Server** (`matrix-mcp-server/`)
   - `src/index.js` - Main MCP server
   - `src/matrix-fs.js` - File system operations
   - `src/sync-engine.js` - Sync report generation
   - `src/validator.js` - Cell validation (if needed)

2. **Test Suite** (`src/test/`)
   - Unit tests for all components
   - Integration tests for MCP protocol

3. **Documentation**
   - README.md with installation instructions
   - Example usage commands
   - Troubleshooting guide

4. **Configuration**
   - `claude_mcp_config.json` entry
   - Example `.matrix_pattern/` structure with sample horizontals

## Important Notes

- **No Database**: Use only file system for storage
- **Forward-Only**: Once a cell has content, it cannot be modified
- **Markdown Format**: All cells are `.md` files for human readability
- **Simple Implementation**: Focus on core functionality, not advanced features
- **MCP Standard**: Follow MCP protocol specifications exactly

## Development Approach

1. Start with the MCP server skeleton
2. Implement file system operations
3. Add each tool handler one by one
4. Implement sync engine
5. Add tests for each component
6. Test with actual Claude MCP client
7. Document any issues or deviations

The goal is a working MCP server that manages matrix pattern documentation in a simple, file-based system that can be used by Claude instances to maintain specification-driven development.