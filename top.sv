// Project F: FPGA Graphics - Square (iCEBreaker 12-bit DVI Pmod)
// (C)2023 Will Green, open source hardware released under the MIT License
// Learn more at https://projectf.io/posts/fpga-graphics/
// A remake of the Google Dino game for the Nand Land FPGA using system-verilog made by John D. Blomberg
// Graphic rendering by Will Green, graphics by Google, game logic by John D. Blomberg

`default_nettype none

module top (
    input  wire logic CLK,       // 25 MHz clock
    input  wire logic SW1,       // jump button
    input  wire logic SW2,       // duck button (maybe will be used idk)
    input  wire logic SW3,       // reset game button
    output      logic VGA_HS,    // VGA horizontal sync
    output      logic VGA_VS,    // VGA vertical sync
    output      logic [2:0] VGA_R,  // 3-bit VGA red
    output      logic [2:0] VGA_G,  // 3-bit VGA green
    output      logic [2:0] VGA_B   // 3-bit VGA blue
    );

    // display sync signals and coordinates
    localparam CORDW = 10;  // screen coordinate width in bits
    logic [CORDW-1:0] sx, sy;
    logic de;
    logic reset = 0;
    // resolution: 640x480px
    simple_480p display (
        .clk_pix(CLK),
        .rst_pix(reset),  // wait for clock lock
        .sx,
        .sy,
        .hsync(VGA_HS),
        .vsync(VGA_VS),
        .de
    );

    // the clock cycles
    integer clockcycles = 0;
    // Variable registers
    reg [0:1] jump = 0;
    reg [0:9] minimum_ground_x = 64;
    reg [0:9] maximum_ground_x = 128;
    reg [0:2] game_state = 0;
    reg [0:2] introduction = 0;
    reg [0:3] run_animation = 0;
    reg [0:1] run_sprite = 0;
    reg [0:8] x_scroll = 0;
    reg [0:6] x_delta = 8;
    reg [0:6] y_delta = 0;
    reg [0:11] y_offset = 0;
    // Sprite registers
    // ground sprites (24x12) 14 tiles of ground listed
    reg [0:23] butte_ground[12];
    initial begin
    butte_ground[0] = 24'b000000001111110000000000;
    butte_ground[1] = 24'b000000111000011000000000;
    butte_ground[2] = 24'b000000100000001100000000;
    butte_ground[3] = 24'b000000100000000100000000;
    butte_ground[4] = 24'b111111100000000111111111;
    butte_ground[5] = 24'b000000000000000000000000;
    butte_ground[6] = 24'b001111100000000011100000;
    butte_ground[7] = 24'b000000000000000000000000;
    butte_ground[8] = 24'b000000001111100000000000;
    butte_ground[9] = 24'b000000000000000001111100;
    butte_ground[10] = 24'b011110000000000000000000;
    butte_ground[11] = 24'b000000000011111000000000;
    end
    reg [0:23] flat_ground[12];
    initial begin
    flat_ground[0] = 24'b000000000000000000000000;
    flat_ground[1] = 24'b000000000000000000000000;
    flat_ground[2] = 24'b000000000000000000000000;
    flat_ground[3] = 24'b000000000000000000000000;
    flat_ground[4] = 24'b111111111111111111111111;
    flat_ground[5] = 24'b000000000000000000000000;
    flat_ground[6] = 24'b011111000111000000000000;
    flat_ground[7] = 24'b000000000000001111110000;
    flat_ground[8] = 24'b000000000000000000000000;
    flat_ground[9] = 24'b000000111111000000000000;
    flat_ground[10] = 24'b011100000000001110001100;
    flat_ground[11] = 24'b000000000000000000000000;
    end
    // Ground tile order
    reg [0:13] groundtileorder = 14'b10010110010101;
    // TRex sprites (22*24, 44 bit width because there are 2 bits per pixel, the second bit represents the border)
    reg [0:44] trex_dead[24];
    initial begin
    trex_dead[0] = 44'b00000000000000000000000000000000000000000000;
    trex_dead[1] = 44'b00000000000000000000000101010101010101010100;
    trex_dead[2] = 44'b00000000000000000000010111111111111111110100;
    trex_dead[3] = 44'b00000000000000000000011111010101111111111101;
    trex_dead[4] = 44'b00000000000000000000011111011101111111111101;
    trex_dead[5] = 44'b00000000000000000000011111010101111111111101;
    trex_dead[6] = 44'b00000000000000000000011111111111111111111101;
    trex_dead[7] = 44'b00000000000000000000011111111111111111111101;
    trex_dead[8] = 44'b00010100000000000001011111111111111111010000;
    trex_dead[9] = 44'b01110100000000010101111111111101010101010000;
    trex_dead[10] = 44'b01110100000001011111111111111101010100000000;
    trex_dead[11] = 44'b01111101010101111111111111111111110100000000;
    trex_dead[12] = 44'b01111111010111111111111111111101110100000000;
    trex_dead[13] = 44'b01111111111111111111111111111101010100000000;
    trex_dead[14] = 44'b01111111111111111111111111111101000000000000;
    trex_dead[15] = 44'b00011111111111111111111111111101000000000000;
    trex_dead[16] = 44'b00000111111111111111111111110100000000000000;
    trex_dead[17] = 44'b00000001111111111111111111010100000000000000;
    trex_dead[18] = 44'b00000000011111111111111101010000000000000000;
    trex_dead[19] = 44'b00000000010111111101111101010000000000000000;
    trex_dead[20] = 44'b00000000000111110100011101000000000000000000;
    trex_dead[21] = 44'b00000000000111010000011101000000000000000000;
    trex_dead[22] = 44'b00000000000111110100011111010000000000000000;
    trex_dead[23] = 44'b00000000000101010100010101010000000000000000;
    end
    reg [0:44] trex_idle[24];
    initial begin
    trex_idle[0] = 44'b00000000000000000000000000000000000000000000;
    trex_idle[1] = 44'b00000000000000000000000101010101010101010100;
    trex_idle[2] = 44'b00000000000000000000010111111111111111110100;
    trex_idle[3] = 44'b00000000000000000000011111011111111111111101;
    trex_idle[4] = 44'b00000000000000000000011111111111111111111101;
    trex_idle[5] = 44'b00000000000000000000011111111111111111111101;
    trex_idle[6] = 44'b00000000000000000000011111111111111111111101;
    trex_idle[7] = 44'b00000000000000000000011111111111010101010101;
    trex_idle[8] = 44'b00010100000000000001011111111111111111010000;
    trex_idle[9] = 44'b01110100000000010101111111111101010101010000;
    trex_idle[10] = 44'b01110100000001011111111111111101010100000000;
    trex_idle[11] = 44'b01111101010101111111111111111111110100000000;
    trex_idle[12] = 44'b01111111010111111111111111111101110100000000;
    trex_idle[13] = 44'b01111111111111111111111111111101010100000000;
    trex_idle[14] = 44'b01111111111111111111111111111101000000000000;
    trex_idle[15] = 44'b00011111111111111111111111111101000000000000;
    trex_idle[16] = 44'b00000111111111111111111111110100000000000000;
    trex_idle[17] = 44'b00000001111111111111111111010100000000000000;
    trex_idle[18] = 44'b00000000011111111111111101010000000000000000;
    trex_idle[19] = 44'b00000000010111111101111101010000000000000000;
    trex_idle[20] = 44'b00000000000111110100011101000000000000000000;
    trex_idle[21] = 44'b00000000000111010000011101000000000000000000;
    trex_idle[22] = 44'b00000000000111110100011111010000000000000000;
    trex_idle[23] = 44'b00000000000101010100010101010000000000000000;
    end
    reg [0:44] trex_walk_1[24];
    initial begin
    trex_walk_1[0] = 44'b00000000000000000000000000000000000000000000;
    trex_walk_1[1] = 44'b00000000000000000000000101010101010101010100;
    trex_walk_1[2] = 44'b00000000000000000000010111111111111111110100;
    trex_walk_1[3] = 44'b00000000000000000000011111011111111111111101;
    trex_walk_1[4] = 44'b00000000000000000000011111111111111111111101;
    trex_walk_1[5] = 44'b00000000000000000000011111111111111111111101;
    trex_walk_1[6] = 44'b00000000000000000000011111111111111111111101;
    trex_walk_1[7] = 44'b00000000000000000000011111111111010101010101;
    trex_walk_1[8] = 44'b00010100000000000001011111111111111111010000;
    trex_walk_1[9] = 44'b01110100000000010101111111111101010101010000;
    trex_walk_1[10] = 44'b01110100000001011111111111111101010100000000;
    trex_walk_1[11] = 44'b01111101010101111111111111111111110100000000;
    trex_walk_1[12] = 44'b01111111010111111111111111111101110100000000;
    trex_walk_1[13] = 44'b01111111111111111111111111111101010100000000;
    trex_walk_1[14] = 44'b01111111111111111111111111111101000000000000;
    trex_walk_1[15] = 44'b00011111111111111111111111111101000000000000;
    trex_walk_1[16] = 44'b00000111111111111111111111110100000000000000;
    trex_walk_1[17] = 44'b00000001111111111111111111010100000000000000;
    trex_walk_1[18] = 44'b00000000011111111111111101010000000000000000;
    trex_walk_1[19] = 44'b00000000010111111101011111010100000000000000;
    trex_walk_1[20] = 44'b00000000000111110100010101010000000000000000;
    trex_walk_1[21] = 44'b00000000000111010000000000000000000000000000;
    trex_walk_1[22] = 44'b00000000000111110100000000000000000000000000;
    trex_walk_1[23] = 44'b00000000000101010100000000000000000000000000;
    end
    reg [0:44] trex_walk_2[24];
    initial begin
    trex_walk_2[0] = 44'b00000000000000000000000000000000000000000000;
    trex_walk_2[1] = 44'b00000000000000000000000101010101010101010100;
    trex_walk_2[2] = 44'b00000000000000000000010111111111111111110100;
    trex_walk_2[3] = 44'b00000000000000000000011111011111111111111101;
    trex_walk_2[4] = 44'b00000000000000000000011111111111111111111101;
    trex_walk_2[5] = 44'b00000000000000000000011111111111111111111101;
    trex_walk_2[6] = 44'b00000000000000000000011111111111111111111101;
    trex_walk_2[7] = 44'b00000000000000000000011111111111010101010101;
    trex_walk_2[8] = 44'b00010100000000000001011111111111111111010000;
    trex_walk_2[9] = 44'b01110100000000010101111111111101010101010000;
    trex_walk_2[10] = 44'b01110100000001011111111111111101010100000000;
    trex_walk_2[11] = 44'b01111101010101111111111111111111110100000000;
    trex_walk_2[12] = 44'b01111111010111111111111111111101110100000000;
    trex_walk_2[13] = 44'b01111111111111111111111111111101010100000000;
    trex_walk_2[14] = 44'b01111111111111111111111111111101000000000000;
    trex_walk_2[15] = 44'b00011111111111111111111111111101000000000000;
    trex_walk_2[16] = 44'b00000111111111111111111111110100000000000000;
    trex_walk_2[17] = 44'b00000001111111111111111111010100000000000000;
    trex_walk_2[18] = 44'b00000000011111111111111101010000000000000000;
    trex_walk_2[19] = 44'b00000000010111110101111101010000000000000000;
    trex_walk_2[20] = 44'b00000000000101111101011101000000000000000000;
    trex_walk_2[21] = 44'b00000000000001010100011101000000000000000000;
    trex_walk_2[22] = 44'b00000000000000000000011111010000000000000000;
    trex_walk_2[23] = 44'b00000000000000000000010101010000000000000000;
    end
    
    // define the sprites and background
    // ground
    logic ground;
    always_comb begin
        // tile resolution: 24x12
         ground = (((butte_ground[((sy+12)/2)%12][((sx+x_scroll+12)/2)%24]==1)&&(groundtileorder[((sx+x_scroll)/24)%14]==1 && (sy+12)/24==19))||((flat_ground[((sy+12)/2)%12][((sx+x_scroll+12)/2)%24]==1)&&groundtileorder[((sx+x_scroll)/24)%14]==0 && (sy>=448 && sy<=472))) && (((sy<390-y_offset||sy>462-y_offset)||(sx<66||sx>132))||(((trex_idle[(((sy-30+y_offset)/3))%24][((sx/3)%22)*2]==0)&&(jump==1||game_state==0))||((trex_walk_1[(((sy-30+y_offset)/3))%24][((sx/3)%22)*2]==0)&&(run_sprite==1&&jump==0&&game_state==1))||((trex_walk_2[(((sy-30+y_offset)/3))%24][((sx/3)%22)*2]==0)&&(run_sprite==2&&jump==0&&game_state==1)))) && (sx>=minimum_ground_x&&sx<=maximum_ground_x);
    end
    // t rex
    logic t_rex;
    always_comb begin
        // dinosaur resolution: 22x24
         t_rex = (((trex_idle[(((sy-30+y_offset)/3))%24][(((sx/3)%22)*2)-1]==1)&&(jump==1||game_state==0))||((trex_walk_1[(((sy-30+y_offset)/3))%24][(((sx/3)%22)*2)-1]==1)&&(run_sprite==1&&jump==0&&game_state==1))||((trex_walk_2[(((sy-30+y_offset)/3))%24][(((sx/3)%22)*2)-1]==1)&&(run_sprite==2&&jump==0&&game_state==1))) && (sy>=390-y_offset && sy<=462-y_offset) && (sx>=66 && sx<=132);
    end
    
    // paint color: gray inside sprites, white outside
    logic [2:0] paint_r, paint_g, paint_b;
    always_comb begin
        paint_r = (ground||t_rex) ? 3'b011 : 3'b111;
        paint_g = (ground||t_rex) ? 3'b011 : 3'b111;
        paint_b = (ground||t_rex) ? 3'b011 : 3'b111;
    end

    // display color: paint color black in blanking interval
    logic [2:0] display_r, display_g, display_b;
    always_comb begin
        display_r = (de) ? paint_r : 3'b000;
        display_g = (de) ? paint_g : 3'b000;
        display_b = (de) ? paint_b : 3'b000;
    end

    always_ff @(posedge CLK) begin
        VGA_R <= display_r;
        VGA_G <= display_g;
        VGA_B <= display_b;
        clockcycles = clockcycles + 1;
        // The game runs at 40 fps, because there are 25 million clock cycles per second with the clock speed being 25 MHz, and 2500000/625000 = 40
        if (clockcycles > 625000)
        begin 
            // Reset clock cycles
            clockcycles = 0;
            // Game logic
            // Scroll screen if game state = 1
            if (game_state == 1) x_scroll <= x_scroll + x_delta;
            // Reset scroll using modulus
            if (x_scroll > 335) x_scroll <= x_scroll%336;
            // Jump
            if(SW1==1 && jump==0 && introduction!=2) begin
            y_delta <= 30;
            jump <= 1;
            end
            if (jump == 1) begin
            y_offset <= y_offset + (y_delta-15);
            y_delta <= y_delta - 1;
            if (y_delta < 1) begin
                jump <= 0;
                y_delta <= 0;
            end;
            end;
            // Run animation
            run_animation <= run_animation+1;
            if (run_animation > 11) run_animation <= 0;
            if (run_animation < 6) run_sprite <= 1;
            if (run_animation > 5) run_sprite <= 2;
            // Introduction stages
            if (introduction==0&&jump==1) introduction <= 1;
            if (introduction==1&&jump==0) introduction <= 2;
            if (introduction==2) begin
                if(minimum_ground_x>=32) minimum_ground_x <= minimum_ground_x-32;
                if(maximum_ground_x<=608) maximum_ground_x <= maximum_ground_x+32;
                if(minimum_ground_x<32&&maximum_ground_x>608) introduction <= 3;
            end;
            if(introduction==3&&game_state==0) game_state <= 1;
        end;
    end

endmodule