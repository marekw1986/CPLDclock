----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    11:33:30 11/18/2020 
-- Design Name: 
-- Module Name:    FDivider - Behavioral 
-- Project Name: 
-- Target Devices: 
-- Tool versions: 
-- Description: 
--
-- Dependencies: 
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx primitives in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity FDivider is
	port (Clk : in STD_LOGIC;
			Sync : in STD_LOGIC;  -- pulse (from F8ms domain): re-phase the 1s tick
			FSec : out STD_LOGIC;
			F8ms : out STD_LOGIC;
			F250ms : out STD_LOGIC);
end FDivider;

architecture Behavioral of FDivider is
	signal FDivCnt : unsigned (14 downto 0);
	signal sync_s : STD_LOGIC_VECTOR(2 downto 0) := (others => '0');
	-- Value loaded into FDivCnt(14 downto 8) on Sync. Sync arrives roughly
	-- 160 ms after the DCF77 second-0 mark (100 ms bit-0 pulse + receiver
	-- filtering), so the counter is advanced by ~156 ms (0x1400 / 32768 Hz):
	-- the next FSec falling edge (seconds tick) then lands ~1 s after the mark.
	constant SYNC_PRESET : unsigned(6 downto 0) := "0010100";
begin
	FDividerInstance : process (Clk)
	begin
		if rising_edge(Clk) then
			sync_s <= sync_s(1 downto 0) & Sync;
			if sync_s(1) = '1' and sync_s(2) = '0' then
				-- only the upper bits are touched, so F8ms keeps running glitch-free
				FDivCnt(14 downto 8) <= SYNC_PRESET;
				FDivCnt(7 downto 0) <= FDivCnt(7 downto 0) + 1;
			else
				FDivCnt <= FDivCnt + 1;
			end if;
		end if;
	end process;
	FSec <= FDivCnt (FDivCnt'left);
	F8ms <= FDivCnt(7);
	F250ms <= FDivCnt(12);
end Behavioral;

