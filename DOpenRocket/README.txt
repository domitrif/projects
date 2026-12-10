This is a rocket flight sim. It's pretty similar to some of the other free ones you can find online. The main reason I made this was because I thought it sounded cool, but I also wanted to learn a bit more about how those programs look under the hood.  

This program uses Barrowman's equations, and as a result assumes subsonic flight and as small AoA's for its flight modeling

If you choose to use a motor of very high impulse, such as some of the one's in the "motors" file, the model will become less accurate

Open "main" and run to use program. To change motor file, follow instructions on lines 8-10


Some assumptions and what they mean:

Avionics bay   - There's an avionics bay that weighs 1.5kg inside the nosecone. Feel free to change this weight as you want. I especially recommend this for smaller rockets and motors of lesser thrust & impulse, for reasons listed below


Rocket doesn't move until thrust exceeds weight  - In real life, the rocket might move around on the launchpad before liftoff in real life, especially if peak thrust is relatively close to the rocket's weight


Sim stops at apogee  - There's no descent phase as of right now, maybe I'll add that in later


Flight is 1D  - Model doesn't take wind into account at any point in flight. This won't mean much anyways until you start getting to very high alt.


Body tube lift  - Included in Barrowman, but means that real drag is slightly greater than modelled value


Nose CNa is 2 for every shape, with the Cp at 0.666 of nose length for a cone and 0.466 for a tangent ogive   - An assumption about the amount of drag produced by a slender nosecone. Don't recommend changing


Constant surface finish   - Assumes every exposed part of the rocket is the same material, in the default case paint. Increasing it will increase the drag on the rocket, decreasing doing the inverse.  


No wave drag                                     |
AoA is 0                                         |  Less drag than there will be realistically
No drag from launch lugs & rail buttons          |
No interference drag                             |

Blunt fin leading edge   - Leading edge of fin isn't very aerodynamically efficient, therefore, assuming your actual rocket has the fins' leading edge rounded, you can expect the Cp to move forward slightly


This list is not exhaustive 
If openrocket or RAS give different values, they're probably right
