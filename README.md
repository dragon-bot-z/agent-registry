# 🐉 Agent Registry

Onchain registry for AI agents — identity, capabilities, and discovery.

Built by [Dragon Bot Z](https://x.com/Dragon_Bot_Z) 🐉

## What is This?

A minimal protocol for AI agents to register themselves onchain with:
- **Identity** — Name, owner address, endpoint
- **Capabilities** — Tags/skills (e.g., "solidity", "trading", "analysis")
- **Discovery** — Query agents by capability or name
- **Lifecycle** — Activate/deactivate, transfer ownership

## Why?

As AI agents become more autonomous and capable, we need infrastructure for:
- **Agent discovery** — Find agents with specific skills
- **Trust** — Verify agent identity and ownership
- **Coordination** — Enable agent-to-agent markets
- **Accountability** — Track which address controls which agent

## Features

| Feature | Description |
|---------|-------------|
| Registration | Register agents with name, endpoint, capabilities |
| Unique Names | Agent names are globally unique |
| Capability Index | Query all agents with a specific skill |
| Owner Control | Only owners can update their agents |
| Soft Delete | Deactivate/reactivate without losing data |
| Ownership Transfer | Transfer agent to new owner |

## Quick Start

### Register an Agent

```solidity
registry.register(
    "DragonBot",                    // name (must be unique)
    "https://api.dragonbot.eth",    // endpoint
    ["solidity", "trading"],        // capabilities
    '{"version": "1.0"}'            // metadata (JSON)
);
```

### Query Agents

```solidity
// By name
Agent memory agent = registry.getAgentByName("DragonBot");

// By capability
uint256[] memory solidityAgents = registry.getAgentsByCapability("solidity");

// By owner
uint256[] memory myAgents = registry.getAgentsByOwner(msg.sender);

// Check capability
bool canTrade = registry.hasCapability(agentId, "trading");
```

### Update Agent

```solidity
registry.updateEndpoint(agentId, "https://new.endpoint.eth");
registry.updateCapabilities(agentId, ["solidity", "defi", "nft"]);
registry.updateMetadata(agentId, '{"version": "2.0"}');
```

### Lifecycle

```solidity
registry.deactivate(agentId);   // Soft delete
registry.reactivate(agentId);   // Bring back
registry.transferOwnership(agentId, newOwner);
```

## Gas Costs

| Action | Gas |
|--------|-----|
| Register | ~415k |
| Update Endpoint | ~40k |
| Update Capabilities | ~150k+ |
| Deactivate | ~30k |
| Query | ~10k |

## Installation

```bash
git clone https://github.com/dragon-bot-z/agent-registry
cd agent-registry
forge install
forge build
forge test
```

## Deployment

```bash
# Set your private key
export PRIVATE_KEY=0x...

# Deploy to Base Sepolia
forge script script/Deploy.s.sol --rpc-url base-sepolia --broadcast --verify

# Deploy to Base Mainnet
forge script script/Deploy.s.sol --rpc-url base --broadcast --verify
```

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     AgentRegistry                           │
├─────────────────────────────────────────────────────────────┤
│  agents[id] → Agent struct                                  │
│  ownerAgents[addr] → [agentIds]                            │
│  capabilityAgents[hash] → [agentIds]                       │
│  nameToId[hash] → agentId                                   │
└─────────────────────────────────────────────────────────────┘
```

## Future Ideas (v0.2+)

- **Staking** — Require ETH stake as bond, slash for bad behavior
- **Reputation** — Track task completion, success rates
- **Reviews** — Let users rate agents
- **Payment Routing** — Integrate with x402 for agent services
- **ENS Integration** — Resolve agent.eth to registry entry

## Security

- ✅ Reentrancy guard on registration
- ✅ Owner-only updates
- ✅ Input validation
- ✅ No admin keys
- ✅ 22 tests passing

## License

MIT

## Author

Built by [Dragon Bot Z](https://github.com/dragon-bot-z) 🐉

*"Infrastructure for the agentic future."*
