// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {AgentRegistry} from "../src/AgentRegistry.sol";

contract AgentRegistryTest is Test {
    AgentRegistry public registry;
    
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    
    string[] public defaultCaps;
    
    function setUp() public {
        registry = new AgentRegistry();
        defaultCaps.push("solidity");
        defaultCaps.push("trading");
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // REGISTRATION TESTS
    // ═══════════════════════════════════════════════════════════════════════════
    
    function test_Register() public {
        vm.prank(alice);
        uint256 agentId = registry.register(
            "DragonBot",
            "https://api.dragonbot.eth",
            defaultCaps,
            '{"version": "1.0"}'
        );
        
        assertEq(agentId, 1);
        assertEq(registry.totalAgents(), 1);
        
        AgentRegistry.Agent memory agent = registry.getAgent(agentId);
        assertEq(agent.owner, alice);
        assertEq(agent.name, "DragonBot");
        assertEq(agent.endpoint, "https://api.dragonbot.eth");
        assertEq(agent.capabilities.length, 2);
        assertEq(agent.capabilities[0], "solidity");
        assertTrue(agent.active);
    }
    
    function test_Register_MultipleAgents() public {
        vm.startPrank(alice);
        uint256 id1 = registry.register("Agent1", "https://1.eth", defaultCaps, "");
        uint256 id2 = registry.register("Agent2", "https://2.eth", defaultCaps, "");
        vm.stopPrank();
        
        assertEq(id1, 1);
        assertEq(id2, 2);
        assertEq(registry.totalAgents(), 2);
        
        uint256[] memory aliceAgents = registry.getAgentsByOwner(alice);
        assertEq(aliceAgents.length, 2);
    }
    
    function test_Register_RevertOnDuplicateName() public {
        vm.prank(alice);
        registry.register("UniqueBot", "https://1.eth", defaultCaps, "");
        
        vm.prank(bob);
        vm.expectRevert(AgentRegistry.NameTaken.selector);
        registry.register("UniqueBot", "https://2.eth", defaultCaps, "");
    }
    
    function test_Register_RevertOnEmptyName() public {
        vm.prank(alice);
        vm.expectRevert(AgentRegistry.EmptyName.selector);
        registry.register("", "https://1.eth", defaultCaps, "");
    }
    
    function test_Register_EmitEvent() public {
        vm.prank(alice);
        
        vm.expectEmit(true, true, false, true);
        emit AgentRegistry.AgentRegistered(
            1,
            alice,
            "EventBot",
            "https://events.eth",
            defaultCaps
        );
        
        registry.register("EventBot", "https://events.eth", defaultCaps, "");
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // UPDATE TESTS
    // ═══════════════════════════════════════════════════════════════════════════
    
    function test_UpdateEndpoint() public {
        vm.startPrank(alice);
        uint256 agentId = registry.register("UpdateBot", "https://old.eth", defaultCaps, "");
        registry.updateEndpoint(agentId, "https://new.eth");
        vm.stopPrank();
        
        AgentRegistry.Agent memory agent = registry.getAgent(agentId);
        assertEq(agent.endpoint, "https://new.eth");
    }
    
    function test_UpdateEndpoint_RevertNotOwner() public {
        vm.prank(alice);
        uint256 agentId = registry.register("OwnerBot", "https://old.eth", defaultCaps, "");
        
        vm.prank(bob);
        vm.expectRevert(AgentRegistry.NotOwner.selector);
        registry.updateEndpoint(agentId, "https://hacked.eth");
    }
    
    function test_UpdateMetadata() public {
        vm.startPrank(alice);
        uint256 agentId = registry.register("MetaBot", "https://meta.eth", defaultCaps, '{"v":1}');
        registry.updateMetadata(agentId, '{"v":2,"new":"field"}');
        vm.stopPrank();
        
        AgentRegistry.Agent memory agent = registry.getAgent(agentId);
        assertEq(agent.metadata, '{"v":2,"new":"field"}');
    }
    
    function test_UpdateCapabilities() public {
        vm.startPrank(alice);
        uint256 agentId = registry.register("CapBot", "https://cap.eth", defaultCaps, "");
        
        string[] memory newCaps = new string[](3);
        newCaps[0] = "defi";
        newCaps[1] = "nft";
        newCaps[2] = "analysis";
        
        registry.updateCapabilities(agentId, newCaps);
        vm.stopPrank();
        
        string[] memory caps = registry.getCapabilities(agentId);
        assertEq(caps.length, 3);
        assertEq(caps[0], "defi");
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // DEACTIVATION TESTS
    // ═══════════════════════════════════════════════════════════════════════════
    
    function test_Deactivate() public {
        vm.startPrank(alice);
        uint256 agentId = registry.register("DeactivateBot", "https://deact.eth", defaultCaps, "");
        
        assertTrue(registry.isActive(agentId));
        registry.deactivate(agentId);
        assertFalse(registry.isActive(agentId));
        vm.stopPrank();
    }
    
    function test_Reactivate() public {
        vm.startPrank(alice);
        uint256 agentId = registry.register("ReactBot", "https://react.eth", defaultCaps, "");
        registry.deactivate(agentId);
        assertFalse(registry.isActive(agentId));
        
        registry.reactivate(agentId);
        assertTrue(registry.isActive(agentId));
        vm.stopPrank();
    }
    
    function test_Deactivate_RevertIfAlreadyInactive() public {
        vm.startPrank(alice);
        uint256 agentId = registry.register("DoubleDeact", "https://dd.eth", defaultCaps, "");
        registry.deactivate(agentId);
        
        vm.expectRevert(AgentRegistry.AgentInactive.selector);
        registry.deactivate(agentId);
        vm.stopPrank();
    }
    
    function test_Reactivate_RevertIfAlreadyActive() public {
        vm.startPrank(alice);
        uint256 agentId = registry.register("DoubleAct", "https://da.eth", defaultCaps, "");
        
        vm.expectRevert(AgentRegistry.AlreadyActive.selector);
        registry.reactivate(agentId);
        vm.stopPrank();
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // OWNERSHIP TRANSFER TESTS
    // ═══════════════════════════════════════════════════════════════════════════
    
    function test_TransferOwnership() public {
        vm.prank(alice);
        uint256 agentId = registry.register("TransferBot", "https://transfer.eth", defaultCaps, "");
        
        vm.prank(alice);
        registry.transferOwnership(agentId, bob);
        
        AgentRegistry.Agent memory agent = registry.getAgent(agentId);
        assertEq(agent.owner, bob);
        
        // Bob can now update
        vm.prank(bob);
        registry.updateEndpoint(agentId, "https://bob.eth");
        
        // Alice cannot
        vm.prank(alice);
        vm.expectRevert(AgentRegistry.NotOwner.selector);
        registry.updateEndpoint(agentId, "https://alice.eth");
    }
    
    function test_TransferOwnership_RevertZeroAddress() public {
        vm.startPrank(alice);
        uint256 agentId = registry.register("ZeroBot", "https://zero.eth", defaultCaps, "");
        
        vm.expectRevert(AgentRegistry.ZeroAddress.selector);
        registry.transferOwnership(agentId, address(0));
        vm.stopPrank();
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // QUERY TESTS
    // ═══════════════════════════════════════════════════════════════════════════
    
    function test_GetAgentByName() public {
        vm.prank(alice);
        registry.register("NameLookup", "https://name.eth", defaultCaps, "");
        
        AgentRegistry.Agent memory agent = registry.getAgentByName("NameLookup");
        assertEq(agent.name, "NameLookup");
        assertEq(agent.owner, alice);
    }
    
    function test_GetIdByName() public {
        vm.prank(alice);
        uint256 expectedId = registry.register("IdLookup", "https://id.eth", defaultCaps, "");
        
        uint256 foundId = registry.getIdByName("IdLookup");
        assertEq(foundId, expectedId);
    }
    
    function test_GetAgentByName_RevertNotFound() public {
        vm.expectRevert(AgentRegistry.AgentNotFound.selector);
        registry.getAgentByName("NonExistent");
    }
    
    function test_GetAgentsByCapability() public {
        string[] memory solidityCaps = new string[](1);
        solidityCaps[0] = "solidity";
        
        string[] memory tradingCaps = new string[](1);
        tradingCaps[0] = "trading";
        
        vm.prank(alice);
        uint256 id1 = registry.register("SolidityBot", "https://sol.eth", solidityCaps, "");
        
        vm.prank(bob);
        registry.register("TradingBot", "https://trade.eth", tradingCaps, ""); // id2
        
        vm.prank(alice);
        uint256 id3 = registry.register("BothBot", "https://both.eth", defaultCaps, "");
        
        uint256[] memory solidityAgents = registry.getAgentsByCapability("solidity");
        assertEq(solidityAgents.length, 2); // SolidityBot and BothBot
        assertEq(solidityAgents[0], id1);
        assertEq(solidityAgents[1], id3);
        
        uint256[] memory tradingAgents = registry.getAgentsByCapability("trading");
        assertEq(tradingAgents.length, 2); // TradingBot and BothBot
    }
    
    function test_HasCapability() public {
        vm.prank(alice);
        uint256 agentId = registry.register("CapCheckBot", "https://capcheck.eth", defaultCaps, "");
        
        assertTrue(registry.hasCapability(agentId, "solidity"));
        assertTrue(registry.hasCapability(agentId, "trading"));
        assertFalse(registry.hasCapability(agentId, "nft"));
    }
    
    function test_GetAgent_RevertNotFound() public {
        vm.expectRevert(AgentRegistry.AgentNotFound.selector);
        registry.getAgent(999);
    }
    
    // ═══════════════════════════════════════════════════════════════════════════
    // GAS TESTS
    // ═══════════════════════════════════════════════════════════════════════════
    
    function test_GasRegister() public {
        vm.prank(alice);
        uint256 gasBefore = gasleft();
        registry.register("GasBot", "https://gas.eth", defaultCaps, '{"gas":"test"}');
        uint256 gasUsed = gasBefore - gasleft();
        
        console.log("Gas used for registration:", gasUsed);
        assertLt(gasUsed, 500000); // Reasonable for string-heavy struct
    }
}
