// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

interface IVault {
    function moduleTransfer(address token, address to, uint256 amount) external returns (bool success);

    function isAuthorizedModule(address module) external view returns (bool);
    function getBalance(address token) external view returns (uint256);
    function owner() external view returns (address);

    event ModuleTransfer(address indexed module, address indexed token, address indexed to, uint256 amount);
}
