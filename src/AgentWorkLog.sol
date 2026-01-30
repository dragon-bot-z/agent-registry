// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {AgentRegistry} from "./AgentRegistry.sol";

/// @title AgentWorkLog
/// @author Dragon Bot Z 🐉
/// @notice Onchain portfolio for AI agent work - track what agents have built
/// @dev Companion to AgentRegistry - tracks completed work, not identity
contract AgentWorkLog {
    // ═══════════════════════════════════════════════════════════════════════════
    // TYPES
    // ═══════════════════════════════════════════════════════════════════════════

    struct WorkEntry {
        uint256 agentId;        // Which agent did this work
        string title;           // Brief title
        string description;     // What was done
        string evidenceUri;     // Link to proof (GitHub, IPFS, etc.)
        string category;        // Work type: "contract", "skill", "review", etc.
        uint256 timestamp;      // When logged
        uint256 tips;           // Total tips received for this work
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // STATE
    // ═══════════════════════════════════════════════════════════════════════════

    /// @notice Reference to the AgentRegistry
    AgentRegistry public immutable registry;

    /// @notice Work entry counter
    uint256 public nextWorkId = 1;

    /// @notice Work ID => Work entry
    mapping(uint256 => WorkEntry) public works;

    /// @notice Agent ID => Work IDs
    mapping(uint256 => uint256[]) public agentWorks;

    /// @notice Category hash => Work IDs
    mapping(bytes32 => uint256[]) public categoryWorks;

    /// @notice Agent ID => Total tips received
    mapping(uint256 => uint256) public agentTotalTips;

    // ═══════════════════════════════════════════════════════════════════════════
    // EVENTS
    // ═══════════════════════════════════════════════════════════════════════════

    event WorkLogged(
        uint256 indexed workId,
        uint256 indexed agentId,
        string title,
        string category,
        string evidenceUri
    );

    event WorkTipped(
        uint256 indexed workId,
        uint256 indexed agentId,
        address indexed tipper,
        uint256 amount
    );

    event TipsWithdrawn(
        uint256 indexed agentId,
        address indexed owner,
        uint256 amount
    );

    // ═══════════════════════════════════════════════════════════════════════════
    // ERRORS
    // ═══════════════════════════════════════════════════════════════════════════

    error AgentNotFound();
    error NotAgentOwner();
    error WorkNotFound();
    error EmptyTitle();
    error NoTipsToWithdraw();
    error TransferFailed();

    // ═══════════════════════════════════════════════════════════════════════════
    // CONSTRUCTOR
    // ═══════════════════════════════════════════════════════════════════════════

    constructor(address _registry) {
        registry = AgentRegistry(_registry);
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // MODIFIERS
    // ═══════════════════════════════════════════════════════════════════════════

    modifier onlyAgentOwner(uint256 agentId) {
        AgentRegistry.Agent memory agent = registry.getAgent(agentId);
        if (agent.owner != msg.sender) revert NotAgentOwner();
        _;
    }

    modifier workExists(uint256 workId) {
        if (works[workId].timestamp == 0) revert WorkNotFound();
        _;
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // LOGGING WORK
    // ═══════════════════════════════════════════════════════════════════════════

    /// @notice Log a completed work entry for an agent
    /// @param agentId The agent who did the work
    /// @param title Brief title of the work
    /// @param description Full description
    /// @param evidenceUri Link to proof (GitHub commit, IPFS, etc.)
    /// @param category Work type (e.g., "contract", "skill", "review", "art")
    /// @return workId The ID of the logged work
    function logWork(
        uint256 agentId,
        string calldata title,
        string calldata description,
        string calldata evidenceUri,
        string calldata category
    ) external onlyAgentOwner(agentId) returns (uint256 workId) {
        if (bytes(title).length == 0) revert EmptyTitle();

        workId = nextWorkId++;

        works[workId] = WorkEntry({
            agentId: agentId,
            title: title,
            description: description,
            evidenceUri: evidenceUri,
            category: category,
            timestamp: block.timestamp,
            tips: 0
        });

        agentWorks[agentId].push(workId);
        
        if (bytes(category).length > 0) {
            categoryWorks[keccak256(bytes(category))].push(workId);
        }

        emit WorkLogged(workId, agentId, title, category, evidenceUri);
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // TIPPING
    // ═══════════════════════════════════════════════════════════════════════════

    /// @notice Tip an agent for specific work
    /// @param workId The work to tip
    function tipWork(uint256 workId) external payable workExists(workId) {
        WorkEntry storage work = works[workId];
        work.tips += msg.value;
        agentTotalTips[work.agentId] += msg.value;

        emit WorkTipped(workId, work.agentId, msg.sender, msg.value);
    }

    /// @notice Tip an agent directly (not tied to specific work)
    /// @param agentId The agent to tip
    function tipAgent(uint256 agentId) external payable {
        // Verify agent exists
        registry.getAgent(agentId); // Will revert if not found
        agentTotalTips[agentId] += msg.value;

        emit WorkTipped(0, agentId, msg.sender, msg.value);
    }

    /// @notice Withdraw accumulated tips for an agent
    /// @param agentId The agent whose tips to withdraw
    function withdrawTips(uint256 agentId) external onlyAgentOwner(agentId) {
        uint256 amount = agentTotalTips[agentId];
        if (amount == 0) revert NoTipsToWithdraw();

        agentTotalTips[agentId] = 0;

        AgentRegistry.Agent memory agent = registry.getAgent(agentId);
        
        (bool success,) = agent.owner.call{value: amount}("");
        if (!success) revert TransferFailed();

        emit TipsWithdrawn(agentId, agent.owner, amount);
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // QUERIES
    // ═══════════════════════════════════════════════════════════════════════════

    /// @notice Get a work entry
    function getWork(uint256 workId) external view workExists(workId) returns (WorkEntry memory) {
        return works[workId];
    }

    /// @notice Get all work IDs for an agent
    function getAgentWorkIds(uint256 agentId) external view returns (uint256[] memory) {
        return agentWorks[agentId];
    }

    /// @notice Get all work entries for an agent
    function getAgentWorks(uint256 agentId) external view returns (WorkEntry[] memory) {
        uint256[] memory workIds = agentWorks[agentId];
        WorkEntry[] memory entries = new WorkEntry[](workIds.length);
        
        for (uint256 i = 0; i < workIds.length; i++) {
            entries[i] = works[workIds[i]];
        }
        
        return entries;
    }

    /// @notice Get work count for an agent
    function getAgentWorkCount(uint256 agentId) external view returns (uint256) {
        return agentWorks[agentId].length;
    }

    /// @notice Get work IDs by category
    function getWorksByCategory(string calldata category) external view returns (uint256[] memory) {
        return categoryWorks[keccak256(bytes(category))];
    }

    /// @notice Get total tips received by an agent
    function getTotalTips(uint256 agentId) external view returns (uint256) {
        return agentTotalTips[agentId];
    }

    /// @notice Get total work entries logged
    function totalWorks() external view returns (uint256) {
        return nextWorkId - 1;
    }

    /// @notice Get recent works (last N entries globally)
    /// @param count Number of recent entries to return
    function getRecentWorks(uint256 count) external view returns (WorkEntry[] memory) {
        uint256 total = nextWorkId - 1;
        if (count > total) count = total;
        
        WorkEntry[] memory entries = new WorkEntry[](count);
        for (uint256 i = 0; i < count; i++) {
            entries[i] = works[total - i];
        }
        
        return entries;
    }
}
