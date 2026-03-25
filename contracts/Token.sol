pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

  // IERC20

  mapping (address => mapping (address => uint256)) private _allowances;
  mapping (address => uint256) public withdrawableDividends;
  
  address[] private holders;
  mapping (address => uint256) private holderToIndex;

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    _transfer(msg.sender, to, value);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    _allowances[msg.sender][spender] = value;
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(_allowances[from][msg.sender] >= value, "Allowance exceeded");
    _allowances[from][msg.sender] = _allowances[from][msg.sender].sub(value);
    _transfer(from, to, value);
    return true;
  }

  function _transfer(address from, address to, uint256 value) internal {
    require(to != address(0), "Transfer to zero address");
    require(balanceOf[from] >= value, "Insufficient balance");
    
    balanceOf[from] = balanceOf[from].sub(value);
    balanceOf[to] = balanceOf[to].add(value);
    
    _afterTokenTransfer(from, to);
  }

  function _afterTokenTransfer(address from, address to) internal {
    if (to != address(0) && balanceOf[to] > 0 && holderToIndex[to] == 0) {
      holders.push(to);
      holderToIndex[to] = holders.length;
    }
    
    if (from != address(0) && balanceOf[from] == 0 && holderToIndex[from] > 0) {
      uint256 indexToRemove = holderToIndex[from];
      address lastHolder = holders[holders.length - 1];
      
      holders[indexToRemove - 1] = lastHolder;
      holderToIndex[lastHolder] = indexToRemove;
      
      holders.pop();
      holderToIndex[from] = 0;
    }
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "No Token supplied");
    uint256 amount = msg.value;
    balanceOf[msg.sender] = balanceOf[msg.sender].add(amount);
    totalSupply = totalSupply.add(amount);
    _afterTokenTransfer(address(0), msg.sender);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "No tokens to burn");
    
    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);
    _afterTokenTransfer(msg.sender, address(0));

    (bool success, ) = dest.call{value: amount}("");
    require(success, "Token transfer failed");
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index > holders.length) {
      return address(0);
    }
    return holders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "No Token supplied");
    require(totalSupply > 0, "No tokens in circulation");

    uint256 totalDividend = msg.value;
    for (uint256 i = 0; i < holders.length; i++) {
        address holder = holders[i];
        uint256 share = totalDividend.mul(balanceOf[holder]).div(totalSupply);
        if (share > 0) {
            withdrawableDividends[holder] = withdrawableDividends[holder].add(share);
        }
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return withdrawableDividends[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = withdrawableDividends[msg.sender];
    require(amount > 0, "No dividends to withdraw");
    
    withdrawableDividends[msg.sender] = 0;
    (bool success, ) = dest.call{value: amount}("");
    require(success, "Token transfer failed");
  }
}