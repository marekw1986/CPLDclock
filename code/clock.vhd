----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    15:04:08 11/17/2020 
-- Design Name: 
-- Module Name:    clock - Behavioral 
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

entity clock is
	port (
		MainClk : in STD_LOGIC;
		KEY1 : in STD_LOGIC;
		KEY2 : in STD_LOGIC;
		KEY3 : in STD_LOGIC;
		KEY4 : in STD_LOGIC;
		DCF : in STD_LOGIC;
		DIG0 : out STD_LOGIC_VECTOR(7 DOWNTO 0);
		DIG1 : out STD_LOGIC_VECTOR(7 DOWNTO 0);
		DIG2 : out STD_LOGIC_VECTOR(7 DOWNTO 0);
		DIG3 : out STD_LOGIC_VECTOR(7 DOWNTO 0)
	);
end clock;

architecture Behavioral of clock is

component FDivider
	port (
		Clk : in STD_LOGIC;
		Sync : in STD_LOGIC;
		FSec : out STD_LOGIC;
		F8ms : out STD_LOGIC;
		F250ms : out STD_LOGIC
	);
end component;

component PushButton
	port (
		KClk : in STD_LOGIC;
		KeyIn : in STD_LOGIC;
		Status : out STD_LOGIC
	);
end component;

component decconv
	port (
		A : in STD_LOGIC;
		B : in STD_LOGIC;
		C : in STD_LOGIC;
		D : in STD_LOGIC;
		Seg_A : out STD_LOGIC;
		Seg_B : out STD_LOGIC;
		Seg_C : out STD_LOGIC;
		Seg_D : out STD_LOGIC;
		Seg_E : out STD_LOGIC;
		Seg_F : out STD_LOGIC;
		Seg_G : out STD_LOGIC	
	);
end component;

component bcdcnt60_ld
	port (
		clk : in STD_LOGIC;
		ce : in STD_LOGIC;
		load : in STD_LOGIC;
		loadval : in STD_LOGIC_VECTOR(7 DOWNTO 0);
		clkout : out STD_LOGIC;
		val : out STD_LOGIC_VECTOR(7 DOWNTO 0)
	);
end component;

component bcdcnt24_ld
	port (
		clk : in STD_LOGIC;
		ce : in STD_LOGIC;
		load : in STD_LOGIC;
		loadval : in STD_LOGIC_VECTOR(7 DOWNTO 0);
		clkout : out STD_LOGIC;
		val : out STD_LOGIC_VECTOR(7 DOWNTO 0)
	);
end component;

component DCF77Rx
	port (
		Clk : in STD_LOGIC;
		DCFIn : in STD_LOGIC;
		EnableDCF : in STD_LOGIC;
		MinuteOut : out STD_LOGIC_VECTOR(7 DOWNTO 0);
		HourOut : out STD_LOGIC_VECTOR(7 DOWNTO 0);
		LoadPulse : out STD_LOGIC;
		SecReset : out STD_LOGIC;
		Locked : out STD_LOGIC
	);
end component;

signal secondsbcd : STD_LOGIC_VECTOR(7 DOWNTO 0);
signal minutesbcd : STD_LOGIC_VECTOR(7 DOWNTO 0);
signal hoursbcd : STD_LOGIC_VECTOR(7 DOWNTO 0);
signal indisp0 : STD_LOGIC_VECTOR(7 DOWNTO 0); 
signal indisp1 : STD_LOGIC_VECTOR(7 DOWNTO 0); 
signal F8ms : STD_LOGIC;
signal F250ms : STD_LOGIC;
signal FSec : STD_LOGIC;
signal FMin : STD_LOGIC;
signal FHour : STD_LOGIC;
signal dot : STD_LOGIC;
signal chmod : STD_LOGIC;
signal settime : STD_LOGIC;
signal sethour : STD_LOGIC;
signal setminute : STD_LOGIC;
signal showhr : STD_LOGIC := '0';
signal setmode : STD_LOGIC := '0';
-- all timekeeping runs synchronously on F8ms; these are 1-tick enables
signal fsec_d : STD_LOGIC := '0';
signal sethour_d : STD_LOGIC := '0';
signal setminute_d : STD_LOGIC := '0';
signal sec_ce : STD_LOGIC;
signal min_ce : STD_LOGIC;
signal hr_ce : STD_LOGIC;
signal sec_load : STD_LOGIC;
-- DCF77
signal dcf_en : STD_LOGIC;
signal dcf_min : STD_LOGIC_VECTOR(7 DOWNTO 0);
signal dcf_hour : STD_LOGIC_VECTOR(7 DOWNTO 0);
signal dcf_load : STD_LOGIC;
signal dcf_secrst : STD_LOGIC;
signal dcf_locked : STD_LOGIC;

begin

	dzielnik : FDivider port map (
		Clk => MainClk,
		Sync => dcf_secrst,
		FSec => FSec,
		F8ms => F8ms,
		F250ms => F250ms
	);
	
	modeBtn : PushButton port map (
		KClk => F8ms,
		KeyIn => KEY1,
		Status => chmod
	);
	
	setBtn : PushButton port map (
		KClk => F8ms,
		KeyIn => KEY2,
		Status => settime
	);

	setHr : PushButton port map (
		KClk => F8ms,
		KeyIn => KEY3,
		Status => sethour
	);	

	setMn : PushButton port map (
		KClk => F8ms,
		KeyIn => KEY4,
		Status => setminute
	);		
	
	dcfrx : DCF77Rx port map (
		Clk => F8ms,
		DCFIn => DCF,
		EnableDCF => dcf_en,
		MinuteOut => dcf_min,
		HourOut => dcf_hour,
		LoadPulse => dcf_load,
		SecReset => dcf_secrst,
		Locked => dcf_locked
	);

	-- edge detectors (F8ms domain) for the 1 Hz tick and the set buttons
	edge_proc : process(F8ms)
	begin
		if rising_edge(F8ms) then
			fsec_d <= FSec;
			sethour_d <= sethour;
			setminute_d <= setminute;
		end if;
	end process;

	sec_ce <= fsec_d and not FSec;  -- FSec falling edge, as in the old ripple counter
	min_ce <= FMin when (setmode = '0') else (setminute and not setminute_d);
	hr_ce <= FHour when (setmode = '0') else (sethour and not sethour_d);
	sec_load <= settime or dcf_secrst;  -- holding KEY2 keeps seconds at 00
	dcf_en <= not setmode;  -- manual setting has priority over DCF77

	seccount : bcdcnt60_ld
		port map (
			clk => F8ms,
			ce => sec_ce,
			load => sec_load,
			loadval => x"00",
			clkout => FMin,
			val => secondsbcd
		);
		
	mincount : bcdcnt60_ld
		port map (
			clk => F8ms,
			ce => min_ce,
			load => dcf_load,
			loadval => dcf_min,
			clkout => FHour,
			val => minutesbcd
		);
		
	hourcount : bcdcnt24_ld
		port map (
			clk => F8ms,
			ce => hr_ce,
			load => dcf_load,
			loadval => dcf_hour,
			clkout => open,
			val => hoursbcd
		);	
	
	display1 : decconv port map (
		A => indisp0(0),
		B => indisp0(1),
		C => indisp0(2),
		D => indisp0(3),
		Seg_A => DIG1(0),
		Seg_B => DIG1(1),
		Seg_C => DIG1(2),
		Seg_D => DIG1(3),
		Seg_E => DIG1(4),
		Seg_F => DIG1(5),
		Seg_G => DIG1(6)
	);
	
	display10 : decconv port map (
		A => indisp0(4),
		B => indisp0(5),
		C => indisp0(6),
		D => indisp0(7),
		Seg_A => DIG0(0),
		Seg_B => DIG0(1),
		Seg_C => DIG0(2),
		Seg_D => DIG0(3),
		Seg_E => DIG0(4),
		Seg_F => DIG0(5),
		Seg_G => DIG0(6)
	);

	display2 : decconv port map (
		A => indisp1(0),
		B => indisp1(1),
		C => indisp1(2),
		D => indisp1(3),
		Seg_A => DIG3(0),
		Seg_B => DIG3(1),
		Seg_C => DIG3(2),
		Seg_D => DIG3(3),
		Seg_E => DIG3(4),
		Seg_F => DIG3(5),
		Seg_G => DIG3(6)
	);
	
	display20 : decconv port map (
		A => indisp1(4),
		B => indisp1(5),
		C => indisp1(6),
		D => indisp1(7),
		Seg_A => DIG2(0),
		Seg_B => DIG2(1),
		Seg_C => DIG2(2),
		Seg_D => DIG2(3),
		Seg_E => DIG2(4),
		Seg_F => DIG2(5),
		Seg_G => DIG2(6)
	);

	mode_proce : process(chmod, settime)
	begin
		if rising_edge(chmod) then
			showhr <= not showhr;
		end if;
		if rising_edge(settime) then
			setmode <= not setmode;
		end if;
	end process;
	
	indisp0 <= hoursbcd when (showhr = '1') else (others => '1');
	indisp1 <= minutesbcd when (showhr = '1') else secondsbcd;

	DIG0(7) <= dcf_locked;  -- lit once DCF77 time has been taken at least once
	DIG1(7) <= FSec when (setmode = '0') else F250ms;
	DIG2(7) <= '0';	
	DIG3(7) <= DCF;  -- raw receiver signal: should blink once per second

end Behavioral;

