library ieee;
use ieee.std_logic_1164.all;

library leaflib;

entity vtop is
    port (
        a : in  std_logic;
        b : out std_logic
    );
end entity vtop;

architecture rtl of vtop is
begin
    u_leaf : entity leaflib.leaf
        port map (
            a => a,
            b => b
        );
end architecture rtl;
