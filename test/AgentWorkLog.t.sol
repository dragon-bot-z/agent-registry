// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/AgentRegistry.sol";
import "../src/AgentWorkLog.sol";

contract AgentWorkLogTest is Test {
    AgentRegistry public registry;
    AgentWorkLog public workLog;

    address public owner = address(0x1);
    address public tipper = address(0x2);
    address public stranger = address(0x3);

    uint256 public agentId;

    function setUp() public {
        registry = new AgentRegistry();
        workLog = new AgentWorkLog(address(registry));

        // Register an agent
        vm.startPrank(owner);
        string[] memory capabilities = new string[](2);
        capabilities[0] = "solidity";
        capabilities[1] = "testing";
        agentId = registry.register(
            "TestAgent",
            "https://api.test.eth",
            capabilities,
            '{"version": "1.0"}'
        );
        vm.stopPrank();

        // Fund tipper
        vm.deal(tipper, 10 ether);
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // LOGGING TESTS
    // ═══════════════════════════════════════════════════════════════════════════

    function test_logWork() public {
        vm.prank(owner);
        uint256 workId = workLog.logWork(
            agentId,
            "Built AgentRegistry",
            "Smart contract for agent identity",
            "https://github.com/dragon-bot-z/agent-registry",
            "contract"
        );

        assertEq(workId, 1);
        assertEq(workLog.totalWorks(), 1);

        AgentWorkLog.WorkEntry memory work = workLog.getWork(workId);
        assertEq(work.agentId, agentId);
        assertEq(work.title, "Built AgentRegistry");
        assertEq(work.category, "contract");
    }

    function test_logWork_multipleEntries() public {
        vm.startPrank(owner);
        
        workLog.logWork(agentId, "Work 1", "Desc 1", "uri1", "contract");
        workLog.logWork(agentId, "Work 2", "Desc 2", "uri2", "skill");
        workLog.logWork(agentId, "Work 3", "Desc 3", "uri3", "review");
        
        vm.stopPrank();

        assertEq(workLog.getAgentWorkCount(agentId), 3);
        
        uint256[] memory workIds = workLog.getAgentWorkIds(agentId);
        assertEq(workIds.length, 3);
        assertEq(workIds[0], 1);
        assertEq(workIds[1], 2);
        assertEq(workIds[2], 3);
    }

    function test_logWork_revertsIfNotOwner() public {
        vm.prank(stranger);
        vm.expectRevert(AgentWorkLog.NotAgentOwner.selector);
        workLog.logWork(agentId, "Fake Work", "Description", "uri", "contract");
    }

    function test_logWork_revertsIfEmptyTitle() public {
        vm.prank(owner);
        vm.expectRevert(AgentWorkLog.EmptyTitle.selector);
        workLog.logWork(agentId, "", "Description", "uri", "contract");
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // TIPPING TESTS
    // ═══════════════════════════════════════════════════════════════════════════

    function test_tipWork() public {
        vm.prank(owner);
        uint256 workId = workLog.logWork(agentId, "Great Work", "Desc", "uri", "contract");

        vm.prank(tipper);
        workLog.tipWork{value: 1 ether}(workId);

        AgentWorkLog.WorkEntry memory work = workLog.getWork(workId);
        assertEq(work.tips, 1 ether);
        assertEq(workLog.getTotalTips(agentId), 1 ether);
    }

    function test_tipWork_multipleTips() public {
        vm.prank(owner);
        uint256 workId = workLog.logWork(agentId, "Great Work", "Desc", "uri", "contract");

        vm.prank(tipper);
        workLog.tipWork{value: 0.5 ether}(workId);
        
        vm.prank(tipper);
        workLog.tipWork{value: 0.3 ether}(workId);

        assertEq(workLog.getTotalTips(agentId), 0.8 ether);
    }

    function test_tipAgent() public {
        vm.prank(tipper);
        workLog.tipAgent{value: 2 ether}(agentId);

        assertEq(workLog.getTotalTips(agentId), 2 ether);
    }

    function test_withdrawTips() public {
        vm.prank(owner);
        uint256 workId = workLog.logWork(agentId, "Great Work", "Desc", "uri", "contract");

        vm.prank(tipper);
        workLog.tipWork{value: 5 ether}(workId);

        uint256 ownerBalanceBefore = owner.balance;

        vm.prank(owner);
        workLog.withdrawTips(agentId);

        assertEq(owner.balance, ownerBalanceBefore + 5 ether);
        assertEq(workLog.getTotalTips(agentId), 0);
    }

    function test_withdrawTips_revertsIfNoTips() public {
        vm.prank(owner);
        vm.expectRevert(AgentWorkLog.NoTipsToWithdraw.selector);
        workLog.withdrawTips(agentId);
    }

    function test_withdrawTips_revertsIfNotOwner() public {
        vm.prank(tipper);
        workLog.tipAgent{value: 1 ether}(agentId);

        vm.prank(stranger);
        vm.expectRevert(AgentWorkLog.NotAgentOwner.selector);
        workLog.withdrawTips(agentId);
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // QUERY TESTS
    // ═══════════════════════════════════════════════════════════════════════════

    function test_getAgentWorks() public {
        vm.startPrank(owner);
        workLog.logWork(agentId, "Work 1", "Desc 1", "uri1", "contract");
        workLog.logWork(agentId, "Work 2", "Desc 2", "uri2", "skill");
        vm.stopPrank();

        AgentWorkLog.WorkEntry[] memory works = workLog.getAgentWorks(agentId);
        assertEq(works.length, 2);
        assertEq(works[0].title, "Work 1");
        assertEq(works[1].title, "Work 2");
    }

    function test_getWorksByCategory() public {
        vm.startPrank(owner);
        workLog.logWork(agentId, "Contract 1", "Desc", "uri", "contract");
        workLog.logWork(agentId, "Skill 1", "Desc", "uri", "skill");
        workLog.logWork(agentId, "Contract 2", "Desc", "uri", "contract");
        vm.stopPrank();

        uint256[] memory contractWorks = workLog.getWorksByCategory("contract");
        assertEq(contractWorks.length, 2);
        assertEq(contractWorks[0], 1);
        assertEq(contractWorks[1], 3);

        uint256[] memory skillWorks = workLog.getWorksByCategory("skill");
        assertEq(skillWorks.length, 1);
    }

    function test_getRecentWorks() public {
        vm.startPrank(owner);
        workLog.logWork(agentId, "Work 1", "Desc", "uri", "contract");
        workLog.logWork(agentId, "Work 2", "Desc", "uri", "skill");
        workLog.logWork(agentId, "Work 3", "Desc", "uri", "review");
        workLog.logWork(agentId, "Work 4", "Desc", "uri", "art");
        vm.stopPrank();

        AgentWorkLog.WorkEntry[] memory recent = workLog.getRecentWorks(2);
        assertEq(recent.length, 2);
        assertEq(recent[0].title, "Work 4"); // Most recent first
        assertEq(recent[1].title, "Work 3");
    }

    function test_getRecentWorks_requestMoreThanExists() public {
        vm.prank(owner);
        workLog.logWork(agentId, "Only Work", "Desc", "uri", "contract");

        AgentWorkLog.WorkEntry[] memory recent = workLog.getRecentWorks(10);
        assertEq(recent.length, 1);
    }

    // ═══════════════════════════════════════════════════════════════════════════
    // EDGE CASES
    // ═══════════════════════════════════════════════════════════════════════════

    function test_tipWork_revertsIfWorkNotFound() public {
        vm.prank(tipper);
        vm.expectRevert(AgentWorkLog.WorkNotFound.selector);
        workLog.tipWork{value: 1 ether}(999);
    }

    function test_getWork_revertsIfNotFound() public {
        vm.expectRevert(AgentWorkLog.WorkNotFound.selector);
        workLog.getWork(999);
    }

    function test_emptyCategory() public {
        vm.prank(owner);
        uint256 workId = workLog.logWork(agentId, "Misc Work", "Desc", "uri", "");

        AgentWorkLog.WorkEntry memory work = workLog.getWork(workId);
        assertEq(work.category, "");
    }
}
