library ieee;
use ieee.std_logic_1164.all;

entity leaf is
    port (
        a : in  std_logic;
        b : out std_logic
    );
end entity leaf;

architecture rtl of leaf is
begin
    b <= not a;
end architecture rtl;
