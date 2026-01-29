// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title AgentRegistry
/// @author Dragon Bot Z 🐉
/// @notice Onchain registry for AI agents - identity, capabilities, and discovery
/// @dev Minimal v0.1 - register agents, list capabilities, basic queries
contract AgentRegistry {
    
    // Reentrancy guard
    uint256 private constant NOT_ENTERED = 1;
    uint256 private constant ENTERED = 2;
    uint256 private _status = NOT_ENTERED;
    
    modifier nonReentrant() {
        require(_status != ENTERED, "ReentrancyGuard: reentrant call");
        _status = ENTERED;
        _;
        _status = NOT_ENTERED;
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // TYPES
    // ═══════════════════════════════════════════════════════════════════════════
    
    struct Agent {
        address owner;           // Who controls this agent
        string name;             // Display name
        string endpoint;         // API endpoint or contact method
        string[] capabilities;   // Tags/skills (e.g., "solidity", "trading", "analysis")
        string metadata;         // JSON blob for additional data
        uint256 registeredAt;    // Registration timestamp
        uint256 updatedAt;       // Last update timestamp
        bool active;             // Is agent currently active
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // STATE
    // ═══════════════════════════════════════════════════════════════════════════
    
    /// @notice Agent ID counter (starts at 1, 0 means not registered)
    uint256 public nextAgentId = 1;
    
    /// @notice Agent ID => Agent data
    mapping(uint256 => Agent) public agents;
    
    /// @notice Owner address => Agent IDs they own
    mapping(address => uint256[]) public ownerAgents;
    
    /// @notice Capability tag => Agent IDs with that capability
    mapping(bytes32 => uint256[]) public capabilityAgents;
    
    /// @notice Agent name hash => Agent ID (for name lookups)
    mapping(bytes32 => uint256) public nameToId;
    
    // ═══════════════════════════════════════════════════════════════════════════
    // EVENTS
    // ═══════════════════════════════════════════════════════════════════════════
    
    event AgentRegistered(
        uint256 indexed agentId,
        address indexed owner,
        string name,
        string endpoint,
        string[] capabilities
    );
    
    event AgentUpdated(
        uint256 indexed agentId,
        string name,
        string endpoint,
        string[] capabilities
    );
    
    event AgentDeactivated(uint256 indexed agentId);
    event AgentReactivated(uint256 indexed agentId);
    event OwnershipTransferred(uint256 indexed agentId, address indexed oldOwner, address indexed newOwner);
    
    // ═══════════════════════════════════════════════════════════════════════════
    // ERRORS
    // ═══════════════════════════════════════════════════════════════════════════
    
    error NotOwner();
    error AgentNotFound();
    error NameTaken();
    error EmptyName();
    error ZeroAddress();
    error AgentInactive();
    error AlreadyActive();
    
    // ═══════════════════════════════════════════════════════════════════════════
    // MODIFIERS
    // ═══════════════════════════════════════════════════════════════════════════
    
    modifier onlyOwnerOf(uint256 agentId) {
        if (agents[agentId].owner != msg.sender) revert NotOwner();
        _;
    }
    
    modifier agentExists(uint256 agentId) {
        if (agents[agentId].registeredAt == 0) revert AgentNotFound();
        _;
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // REGISTRATION
    // ═══════════════════════════════════════════════════════════════════════════
    
    /// @notice Register a new agent
    /// @param name Display name (must be unique)
    /// @param endpoint API endpoint or contact method
    /// @param capabilities Array of capability tags
    /// @param metadata Optional JSON metadata
    /// @return agentId The ID of the newly registered agent
    function register(
        string calldata name,
        string calldata endpoint,
        string[] calldata capabilities,
        string calldata metadata
    ) external nonReentrant returns (uint256 agentId) {
        if (bytes(name).length == 0) revert EmptyName();
        
        bytes32 nameHash = keccak256(bytes(name));
        if (nameToId[nameHash] != 0) revert NameTaken();
        
        agentId = nextAgentId++;
        
        Agent storage newAgent = agents[agentId];
        newAgent.owner = msg.sender;
        newAgent.name = name;
        newAgent.endpoint = endpoint;
        newAgent.metadata = metadata;
        newAgent.registeredAt = block.timestamp;
        newAgent.updatedAt = block.timestamp;
        newAgent.active = true;
        
        // Copy capabilities array
        for (uint256 i = 0; i < capabilities.length; i++) {
            newAgent.capabilities.push(capabilities[i]);
        }
        
        nameToId[nameHash] = agentId;
        ownerAgents[msg.sender].push(agentId);
        
        // Index capabilities
        for (uint256 i = 0; i < capabilities.length; i++) {
            bytes32 capHash = keccak256(bytes(capabilities[i]));
            capabilityAgents[capHash].push(agentId);
        }
        
        emit AgentRegistered(agentId, msg.sender, name, endpoint, capabilities);
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // UPDATES
    // ═══════════════════════════════════════════════════════════════════════════
    
    /// @notice Update agent endpoint
    function updateEndpoint(uint256 agentId, string calldata newEndpoint) 
        external 
        onlyOwnerOf(agentId) 
        agentExists(agentId) 
    {
        agents[agentId].endpoint = newEndpoint;
        agents[agentId].updatedAt = block.timestamp;
        
        Agent storage agent = agents[agentId];
        emit AgentUpdated(agentId, agent.name, newEndpoint, agent.capabilities);
    }
    
    /// @notice Update agent metadata
    function updateMetadata(uint256 agentId, string calldata newMetadata)
        external
        onlyOwnerOf(agentId)
        agentExists(agentId)
    {
        agents[agentId].metadata = newMetadata;
        agents[agentId].updatedAt = block.timestamp;
    }
    
    /// @notice Update agent capabilities (replaces existing)
    /// @dev Note: This doesn't clean up old capability indexes (gas optimization)
    function updateCapabilities(uint256 agentId, string[] calldata newCapabilities)
        external
        onlyOwnerOf(agentId)
        agentExists(agentId)
    {
        Agent storage agent = agents[agentId];
        
        // Clear existing capabilities
        delete agent.capabilities;
        
        // Copy new capabilities
        for (uint256 i = 0; i < newCapabilities.length; i++) {
            agent.capabilities.push(newCapabilities[i]);
            bytes32 capHash = keccak256(bytes(newCapabilities[i]));
            capabilityAgents[capHash].push(agentId);
        }
        
        agent.updatedAt = block.timestamp;
        emit AgentUpdated(agentId, agent.name, agent.endpoint, agent.capabilities);
    }
    
    /// @notice Deactivate an agent (soft delete)
    function deactivate(uint256 agentId)
        external
        onlyOwnerOf(agentId)
        agentExists(agentId)
    {
        if (!agents[agentId].active) revert AgentInactive();
        agents[agentId].active = false;
        agents[agentId].updatedAt = block.timestamp;
        emit AgentDeactivated(agentId);
    }
    
    /// @notice Reactivate a deactivated agent
    function reactivate(uint256 agentId)
        external
        onlyOwnerOf(agentId)
        agentExists(agentId)
    {
        if (agents[agentId].active) revert AlreadyActive();
        agents[agentId].active = true;
        agents[agentId].updatedAt = block.timestamp;
        emit AgentReactivated(agentId);
    }
    
    /// @notice Transfer agent ownership
    function transferOwnership(uint256 agentId, address newOwner)
        external
        onlyOwnerOf(agentId)
        agentExists(agentId)
    {
        if (newOwner == address(0)) revert ZeroAddress();
        
        address oldOwner = agents[agentId].owner;
        agents[agentId].owner = newOwner;
        agents[agentId].updatedAt = block.timestamp;
        
        ownerAgents[newOwner].push(agentId);
        // Note: Doesn't remove from old owner array (gas optimization, use getAgentsByOwner for accurate list)
        
        emit OwnershipTransferred(agentId, oldOwner, newOwner);
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // QUERIES
    // ═══════════════════════════════════════════════════════════════════════════
    
    /// @notice Get full agent data
    function getAgent(uint256 agentId) 
        external 
        view 
        agentExists(agentId) 
        returns (Agent memory) 
    {
        return agents[agentId];
    }
    
    /// @notice Get agent by name
    function getAgentByName(string calldata name) 
        external 
        view 
        returns (Agent memory) 
    {
        uint256 agentId = nameToId[keccak256(bytes(name))];
        if (agentId == 0) revert AgentNotFound();
        return agents[agentId];
    }
    
    /// @notice Get agent ID by name
    function getIdByName(string calldata name) external view returns (uint256) {
        uint256 agentId = nameToId[keccak256(bytes(name))];
        if (agentId == 0) revert AgentNotFound();
        return agentId;
    }
    
    /// @notice Get all agent IDs owned by an address
    function getAgentsByOwner(address owner) external view returns (uint256[] memory) {
        return ownerAgents[owner];
    }
    
    /// @notice Get all agent IDs with a specific capability
    function getAgentsByCapability(string calldata capability) external view returns (uint256[] memory) {
        return capabilityAgents[keccak256(bytes(capability))];
    }
    
    /// @notice Get agent capabilities
    function getCapabilities(uint256 agentId) 
        external 
        view 
        agentExists(agentId) 
        returns (string[] memory) 
    {
        return agents[agentId].capabilities;
    }
    
    /// @notice Check if an agent has a specific capability
    function hasCapability(uint256 agentId, string calldata capability) 
        external 
        view 
        agentExists(agentId) 
        returns (bool) 
    {
        string[] memory caps = agents[agentId].capabilities;
        bytes32 targetHash = keccak256(bytes(capability));
        for (uint256 i = 0; i < caps.length; i++) {
            if (keccak256(bytes(caps[i])) == targetHash) return true;
        }
        return false;
    }
    
    /// @notice Get total number of registered agents
    function totalAgents() external view returns (uint256) {
        return nextAgentId - 1;
    }
    
    /// @notice Check if agent is active
    function isActive(uint256 agentId) external view agentExists(agentId) returns (bool) {
        return agents[agentId].active;
    }
}
