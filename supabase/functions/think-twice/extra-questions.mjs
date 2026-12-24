// Original prompts and explanations. Classic logic/wordplay categories are not a TV transcript.
// English additions intentionally use the same fallback text in the legacy Spanish fields.
const group=(stage,rows)=>rows.map(([id,prompt,options,right,why])=>({id:'new-'+stage+'-'+id,stage,kind:'choice',prompt:{en:prompt,es:prompt},choices:{en:options.map(String),es:options.map(String)},accepted:[String(right)],answer:{en:String(options[right]),es:String(options[right])},explanation:{en:why,es:why},hint:{en:'Choose one answer.',es:'Choose one answer.'}}));
const FIRST_QUESTIONS=[
group(1,[
 ['ducks','Six ducks and two cats enter a yard. How many cats entered?',[2,6,8,4],0,'Only the two cats count.'],
 ['empty','A box is empty. You put four balls into it. How many balls are in the box now?',[0,1,4,5],2,'All four balls are now inside.'],
 ['leg-count','Which group has the most legs?',['Four ducks','Three cats','Two spiders','Five people'],2,'Ducks: 8; cats: 12; spiders: 16; people: 10.'],
 ['today','What day is one day after yesterday?',['Yesterday','Today','Tomorrow','Two days ago'],1,'Moving forward one day from yesterday brings you to today.'],
 ['letters','How many letters are in the word SEVEN?',[5,7,4,6],0,'S, E, V, E, N: five letters, regardless of the number it names.'],
 ['leftover','There are ten apples. You take three away. How many apples did YOU take?',[7,10,3,13],2,'You took three; seven were left behind.'],
 ['largest','Which of these whole numbers is the largest?',[91,109,99,19],1,'109 is the only three-digit number.'],
 ['middle','In the row A B C D E, which letter is in the middle?',['B','C','D','E'],1,'C has two letters on either side.']
]),
group(2,[
 ['parent','Maya has three daughters: April, June and which person?',['May','Maya','Not enough information','July'],2,'Maya is the parent. Nothing tells us the third daughter\'s name.'],
 ['zero-product','What is 8 × 7 × 6 × 0 × 5?',[1680,0,26,210],1,'Any product containing zero equals zero.'],
 ['without-vowels','Remove A, E, I, O and U from TIGER. What remains?',['TGR','TIG','TGER','TIR'],0,'Removing I and E leaves TGR.'],
 ['book-half','A recording has ten equally long chapters. Which chapter starts its second half?',[5,6,7,10],1,'Chapters 1–5 form the first half; chapter 6 starts the second.'],
 ['socks','A drawer contains only red socks. Without looking, how many socks must you take to have a matching pair?',[1,2,3,4],1,'Every sock is red, so any two match.'],
 ['anagram','Which option can be made by rearranging every letter of LISTEN?',['SILENT','LISTED','TINSELLED','LITTLE'],0,'SILENT uses L, I, S, T, E and N exactly once.'],
 ['double','A number is doubled to make 18. What was the original number?',[8,9,16,36],1,'18 divided by 2 is 9.'],
 ['last-letter','Which word ends with the same letter it starts with?',['LEVEL','CHAIR','TABLE','SHELF'],0,'LEVEL starts and ends with L.']
]),
group(3,[
 ['alphabet','Which comes first in alphabetical order?',['Green gate','Green garden','Grey gate','Green goat'],1,'After the shared “Green ga”, R in garden comes before T in gate.'],
 ['fair-coin','A fair coin has landed tails five times. What is the chance of heads on the next toss?',['1 in 2','1 in 6','Certain','Impossible'],0,'Independent fair tosses still have a one-half chance of heads.'],
 ['hidden-pet','Which word contains the consecutive letters CAT?',['EDUCATE','CABINET','CAPTAIN','CARTON'],0,'EDU-CAT-E contains CAT.'],
 ['equal-days','Which is longest?',['48 hours','2 days','2,880 minutes','They are equal'],3,'Two days are 48 hours, or 2,880 minutes.'],
 ['spaces','Five people stand in a straight line. How many spaces lie between neighbouring people?',[4,5,6,10],0,'A straight line of five people has four internal gaps.'],
 ['week','Starting on Monday, what day is it nine days later?',['Tuesday','Wednesday','Thursday','Sunday'],1,'Seven days return to Monday; two more reach Wednesday.'],
 ['unique-letters','Which word has no repeated letters?',['PLANET','BANANA','PEPPER','LETTER'],0,'All six letters in PLANET are different.'],
 ['sisters','A brother has two sisters. Each sister has just one brother. How many children are there?',[3,4,5,6],0,'Both sisters share the same brother: three children.']
]),
group(4,[
 ['circle-gaps','Eight posts are spaced around a closed circular fence. How many gaps are there between neighbouring posts?',[7,8,9,16],1,'The last post connects back to the first, making eight gaps.'],
 ['pairs','The alphabet pairs are AZ, BY, CX, DW. Which pair comes next?',['EV','EU','FV','EX'],0,'The first letter moves forwards and the second backwards: E and V.'],
 ['slow-clock','A clock loses two minutes each hour. How many minutes does it lose in five hours?',[2,5,7,10],3,'Five lots of two minutes make ten minutes.'],
 ['palindrome','Which word changes when its letters are reversed?',['ROTOR','CIVIC','LEVEL','RIVER'],3,'RIVER becomes REVIR; the other three are palindromes.'],
 ['tile-order','A row reads RED BLUE GREEN. Move the first word to the end. What word is now in the middle?',['RED','BLUE','GREEN','None'],2,'The new order is BLUE GREEN RED.'],
 ['calendar','In a non-leap year, day 60 falls in which month?',['February','March','April','May'],1,'January and February total 59 days, so day 60 is 1 March.'],
 ['count-digits','How many times does the digit 2 occur in 202220?',[2,3,4,5],2,'Its six digits are 2, 0, 2, 2, 2, 0: four twos.'],
 ['machines','Three printers each print one label every ten seconds. How many labels do they print together in twenty seconds?',[2,3,6,9],2,'Each printer makes two labels, for six altogether.']
]),
group(5,[
 ['reverse-days','The days run backwards: Sunday, Saturday, Friday, Thursday. What comes next?',['Monday','Tuesday','Wednesday','Sunday'],2,'Wednesday immediately precedes Thursday.'],
 ['letter-position','With A=1, B=2 and so on, what is C + A + B?',[3,5,6,312],2,'3 + 1 + 2 = 6.'],
 ['pet-anagram','Which animal can be made by rearranging every letter of GOD?',['DOG','GOAT','DODO','FROG'],0,'GOD and DOG have exactly the same three letters.'],
 ['word-numbers','The rule counts letters: FOUR → 4, SEVEN → 5. What does TWELVE become?',[5,6,7,12],1,'TWELVE has six letters.'],
 ['cut-squares','One square sheet is cut once in a straight line from edge to edge. How many separate pieces result?',[1,2,3,4],1,'A single complete straight cut divides the sheet into two pieces.'],
 ['missing-vowels','Which vowel from A, E, I, O, U does not appear in EDUCATION?',['A','E','I','None is missing'],3,'EDUCATION contains all five vowels.'],
 ['rotation','Rotate the row 1 2 3 4 one place to the right, moving the last item to the front. Which number is second?',[1,2,3,4],0,'The rotated row is 4 1 2 3.'],
 ['odd-rhyme','Which word does not rhyme with the other three?',['NIGHT','LIGHT','RIGHT','EIGHT'],3,'EIGHT has a different vowel sound.']
]),
group(6,[
 ['advance-code','A code replaces each letter with the next letter in the alphabet. What does DBU decode to?',['CAT','DOG','BAT','CUT'],0,'Move each coded letter back one place: D→C, B→A, U→T.'],
 ['opposite-code','Replace each letter by its opposite in the alphabet: A↔Z, B↔Y. What does XZG decode to?',['CAT','DOG','COW','BAT'],0,'X↔C, Z↔A and G↔T.'],
 ['centre','After removing the first and last letters of PLANET, which letters remain?',['LANE','LANT','PLAN','ANET'],0,'Remove P and T to leave LANE.'],
 ['order-reverse','Ana is ahead of Bo, and Bo is ahead of Cy. Nobody is tied. Who is last?',['Ana','Bo','Cy','Cannot tell'],2,'The only possible order is Ana, Bo, Cy.'],
 ['vowel-count','How many DIFFERENT vowels occur in RHYTHM? Treat only A, E, I, O and U as vowels.',[0,1,2,3],0,'None of those five vowels occurs; Y does not count under the stated rule.'],
 ['hour','It is 11:45 in the morning. What time is it 35 minutes later?',['12:10 pm','12:20 pm','12:20 am','11:80 am'],1,'Fifteen minutes reach noon; another twenty reach 12:20 pm.'],
 ['square-sequence','Which number is missing? 1, 4, 9, ?, 25, 36',[12,14,16,18],2,'These are consecutive squares: 1², 2², 3², 4², 5², 6².'],
 ['two-row','A two-row display has 7 chairs in each row. Two chairs are removed from EACH row. How many chairs remain?',[5,9,10,12],2,'Each row has five chairs left; two rows give ten.']
]),
group(7,[
 ['alternating','Continue the stated rule: add 3, then double, repeating. 2, 5, 10, 13, 26, ?',[29,39,52,23],0,'After doubling 13 to 26, add 3 to get 29.'],
 ['odd-sum','What is the sum of the first five positive odd numbers?',[15,20,25,30],2,'1 + 3 + 5 + 7 + 9 = 25.'],
 ['buy-sell','You buy a toy for £6, sell it for £9, buy it back for £10 and finally sell it for £14. What is your total profit?',['£3','£4','£7','£9'],2,'Money received is £23 and money spent is £16: profit £7.'],
 ['three-switches','Three switches are OFF. You toggle switch 1, then switches 1 and 2, then all three. How many are ON at the end?',[0,1,2,3],2,'Switch 1 is toggled three times, switch 2 twice and switch 3 once: 1 and 3 are on.'],
 ['different-birthdays','Ava is older than Ben. Ben is younger than Cleo. Which claim MUST be true?',['Ava is older than Cleo','Cleo is older than Ava','Ben is younger than Ava','Ava and Cleo are the same age'],2,'Only Ava\'s and Cleo\'s relationships to Ben are fixed.'],
 ['missing-letter','Alphabet blocks are ABC, DEF, GHI, JKL. What is the LAST letter of the next block?',['M','N','O','P'],2,'The next block is MNO.'],
 ['digit-sum','A two-digit number has tens digit 4 and digit sum 11. What is it?',[47,74,43,411],0,'The units digit is 11 − 4 = 7.'],
 ['all-but','There are 18 balloons. All but seven burst. How many remain unburst?',[7,11,18,0],0,'“All but seven” means seven did not burst.']
]),
group(8,[
 ['second-letter','Sort these words by their SECOND letters. Which comes first?',['CRAB','BOAT','SAND','FISH'],2,'The second letters are R, O, A and I. A comes first.'],
 ['clock-angle','At exactly 3:30, what is the smaller angle between an analogue clock\'s hands?',['60°','75°','90°','105°'],1,'The minute hand is at 180° and the hour hand at 105°; the difference is 75°.'],
 ['discount','A £50 item is discounted by 20%, then its new price rises by 20%. What does it cost?',['£48','£50','£40','£52'],0,'£50 × 0.8 × 1.2 = £48.'],
 ['line-crossings','Four straight lines cross so that every pair meets, with no three meeting at one point. How many crossing points are there?',[4,5,6,8],2,'There is one crossing for each pair: 4 × 3 ÷ 2 = 6.'],
 ['remainder','A number leaves remainder 2 when divided by 5. What remainder does double that number leave when divided by 5?',[0,1,2,4],3,'If n=5k+2, then 2n=10k+4, so the remainder is 4.'],
 ['delete-shift','Start with ABCDE. Remove the middle letter, then move the last letter to the front. What is the result?',['EABD','EABC','DABE','ABDE'],0,'Removing C gives ABDE; moving E to the front gives EABD.'],
 ['race-position','You overtake the runner in third place and pass nobody else. What position are you in?',['First','Second','Third','Fourth'],2,'You take the position of the runner you passed: third.'],
 ['reverse-alphabet','With Z=1, Y=2, X=3 and so on, what is the value of AZ?',[26,27,28,52],1,'A is 26 and Z is 1, totalling 27.']
]),
group(9,[
 ['double-count','In a class of 24, 15 like chess and 12 like cards. Everyone likes at least one. How many like both?',[3,9,12,27],0,'15 + 12 − 24 = 3 were counted twice.'],
 ['four-consecutive','Four consecutive whole numbers sum to 74. What is the smallest?',[16,17,18,19],1,'17 + 18 + 19 + 20 = 74.'],
 ['price-gap','A badge and a ribbon cost £1.40 altogether. The badge costs £1 more than the ribbon. How much is the ribbon?',['10p','20p','30p','40p'],1,'After removing the £1 difference, 40p remains for two equal shares: 20p each.'],
 ['digit-occurrences','How many times does digit 3 appear when writing the integers 1 through 40?',[4,13,14,15],2,'Four unit-position threes (3,13,23,33) plus ten tens-position threes (30–39) total 14.'],
 ['socks-two','A drawer has plenty of red and blue socks. How many must you take, without looking, to guarantee TWO of the same colour?',[2,3,4,5],1,'The first two might differ; the third must match one of them.'],
 ['cube-paint','A solid 3×3×3 cube is painted on every outer face and split into 27 unit cubes. How many small cubes have no paint?',[0,1,6,8],1,'Only the single central cube has no exposed face.'],
 ['coin-two','Two independent fair coins are tossed. What is the chance of exactly one head?',['1/4','1/3','1/2','3/4'],2,'HT and TH are two of the four equally likely outcomes.'],
 ['shared-age','A mother is three times her daughter\'s age. Their ages sum to 48. How old is the daughter?',[8,10,12,16],2,'The four equal age-shares total 48; each share is 12.']
]),
group(10,[
 ['handshakes','Six people each shake hands with every other person once. How many handshakes occur?',[12,15,18,30],1,'There are 6 × 5 ÷ 2 = 15 pairs.'],
 ['sum-multiples','What is the sum of all positive multiples of 7 BELOW 50?',[147,196,203,245],1,'7 × (1+2+3+4+5+6+7) = 7 × 28 = 196.'],
 ['red-without-replacement','A bag has 3 red balls and 2 blue balls. Two are drawn without replacement. What is the chance both are red?',['3/10','2/5','9/25','1/2'],0,'3/5 × 2/4 = 3/10.'],
 ['train-length','A 120-metre train travelling at 20 metres per second passes a stationary pole. How long does the WHOLE train take to pass?',['4 seconds','6 seconds','8 seconds','12 seconds'],1,'The rear must travel one train-length past the pole: 120 ÷ 20 = 6 seconds.'],
 ['two-digit-reverse','Reversing a two-digit number makes it 36 larger. Its digits sum to 10. What was the original number?',[28,37,46,64],1,'73 − 37 = 36, and 3 + 7 = 10.'],
 ['inclusion','Between 1 and 30 inclusive, how many integers are divisible by 2 OR 3?',[15,18,20,25],2,'15 multiples of 2 plus 10 multiples of 3, minus 5 multiples of both, gives 20.'],
 ['broken-stick','A 30 cm stick is cut into three pieces. The middle-length piece is 2 cm longer than the shortest, and the longest is 2 cm longer again. How long is the shortest?',['6 cm','8 cm','10 cm','12 cm'],1,'The lengths are 8, 10 and 12 cm, totalling 30 cm.'],
 ['work-rate','Four identical pumps fill a tank in six hours. At the same constant rate, how long do three pumps take?',['4.5 hours','7 hours','8 hours','9 hours'],2,'The job needs 24 pump-hours; 24 divided by 3 is 8.']
]),
group(11,[
 ['three-coin','Three independent fair coins are tossed. What is the chance of AT LEAST two heads?',['1/4','3/8','1/2','3/4'],2,'HHH, HHT, HTH and THH make four of eight equally likely outcomes.'],
 ['meeting','A walks towards B at 4 km/h; B walks towards A at 6 km/h. They begin 15 km apart. When do they meet?',['1 hour','1.5 hours','2 hours','2.5 hours'],1,'Their closing speed is 10 km/h, so 15 km takes 1.5 hours.'],
 ['square-count','A 3×3 grid contains nine small squares. How many squares of ALL sizes are there?',[9,13,14,16],2,'There are 9 small, 4 medium and 1 large square: 14.'],
 ['rotating-wheel','A wheel turns clockwise 135°, anticlockwise 225°, then clockwise 180°. What is its net turn?',['90° clockwise','90° anticlockwise','180° clockwise','No turn'],0,'135 − 225 + 180 = 90° clockwise.'],
 ['remainder-two','What is the smallest positive integer leaving remainder 1 when divided by 2, 3 AND 4?',[1,7,13,25],0,'1 itself satisfies all three remainder rules; the question does not require a larger number.'],
 ['three-lockers','Exactly one of three lockers contains a prize. A says “The prize is in B”; B says “The prize is not in B”; C says “The prize is not in A”. Exactly ONE statement is true. Where is the prize?',['A','B','C','Impossible'],0,'A and B always disagree, so one is already true. C must be false, placing the prize in A.'],
 ['last-digit','What is the last digit of 7 raised to the power 23?',[1,3,7,9],1,'Powers of 7 end 7,9,3,1 in a four-step cycle; 23 leaves remainder 3.'],
 ['trailing-zero','How many trailing zeroes are there in the decimal integer 10! (10×9×…×1)?',[1,2,3,5],1,'Only the factors 5 and 10 supply factors of five, paired with plentiful twos: two zeroes.']
]),
group(12,[
 ['clock-meet','After 12:00, how many minutes pass before an analogue clock\'s hands next coincide?',['60','65 5/11','66','72'],1,'The minute hand gains at 5.5° per minute and must gain 360°: 360 ÷ 5.5 = 65 5/11.'],
 ['exactly-two','A group has 30 people. 18 drink tea, 17 drink coffee and 8 drink both. How many drink neither?',[1,2,3,5],2,'18 + 17 − 8 = 27 drink at least one, leaving 3.'],
 ['rectangles','How many rectangles, including squares, are in a grid that is 2 cells wide and 3 cells high?',[12,15,18,24],2,'Choose 2 of the 3 vertical boundary lines and 2 of the 4 horizontal lines: 3 × 6 = 18.'],
 ['digit-limit','How many three-digit numbers can use only digits 1, 2 and 3 if adjacent digits must differ? Reuse is otherwise allowed.',[6,9,12,18],2,'Three choices for the first digit, then two for each remaining digit: 3 × 2 × 2 = 12.'],
 ['family-age','A father is four times his son\'s age. In 12 years he will be twice his son\'s age. How old is the son now?',[4,6,8,12],1,'If the son is x, 4x + 12 = 2(x + 12), giving x = 6.'],
 ['circular-order','Four different beads form a circular bracelet. Rotations count as the same, but mirror images count as different. How many arrangements are there?',[3,4,6,12],2,'Fix one bead to remove rotations; the other three have 3! = 6 orders.'],
 ['bags','A bag holds 4 red and 3 blue counters. Two are drawn without replacement. What is the chance they have DIFFERENT colours?',['2/7','3/7','4/7','5/7'],2,'There are 4×3=12 mixed pairs out of 7×6÷2=21 pairs: 12/21 = 4/7.'],
 ['multiples-digits','How many integers from 1 through 100 are divisible by 4 but NOT by 6?',[15,16,17,18],2,'There are 25 multiples of 4. Exclude the 8 multiples of 12, leaving 17.']
]),
group(13,[
 ['binary-no-neighbours','How many length-5 strings of 0s and 1s have no two 1s next to each other?',[8,10,13,16],2,'The counts for lengths 1–5 are 2,3,5,8,13; append 0 or append 01 to shorter valid strings.'],
 ['dice-sum','Two ordinary fair six-sided dice are rolled. What is the chance their sum is exactly 8?',['1/6','5/36','1/9','7/36'],1,'The pairs are (2,6), (3,5), (4,4), (5,3), (6,2): five of 36.'],
 ['prize-placement','Five different prizes go to five different people, one each. Ana must receive prize 1. How many allocations remain possible?',[12,24,60,120],1,'Ana is fixed; the four other prizes have 4! = 24 allocations.'],
 ['leading-zero','How many three-digit numbers have three DIFFERENT digits, chosen from 0, 1, 2 and 3?',[12,18,24,27],1,'Three nonzero choices first, then three choices, then two: 18.'],
 ['paths','On a grid, move only RIGHT or UP from (0,0) to (3,2). How many routes are possible?',[6,8,10,12],2,'Choose which two of the five moves are UP: 5 choose 2 = 10.'],
 ['exactly-one','From six labelled cards, choose exactly two. Three are red and three blue. How many choices have one of EACH colour?',[6,9,12,15],1,'Choose a red card in 3 ways and a blue card in 3 ways: 9.'],
 ['factorial-five','What is the smallest positive integer n for which n! ends with at least THREE zeroes?',[10,12,15,20],2,'A third factor of 5 first arrives at 15, after those in 5 and 10.'],
 ['four-consecutive-product','Four consecutive positive integers have product 360. What is their sum?',[14,18,22,26],1,'3×4×5×6=360, and 3+4+5+6=18.']
]),
group(14,[
 ['derange-four','Four letters go into four addressed envelopes, one each. In how many ways does NO letter reach its correct envelope?',[6,8,9,12],2,'The derangement counts for 2,3,4 are 1,2,9, using D(n)=(n−1)(D(n−1)+D(n−2)).'],
 ['three-heads','A fair coin is tossed five times. What is the chance of exactly three heads?',['5/32','5/16','3/8','1/2'],1,'Choose which three of five tosses are heads: 10 out of 32, or 5/16.'],
 ['four-digit-divisibility','Use 1, 2, 3 and 4 once each to make a four-digit number divisible by 4. How many numbers can you make?',[4,6,8,12],1,'The valid final pairs are 12, 24 and 32. Each allows the two remaining digits in either order, making 3 × 2 = 6 numbers.'],
 ['truth-boxes','Three boxes each display a statement. A: “The prize is in A.” B: “The prize is in A.” C: “The prize is not in C.” Exactly TWO statements are true. Where is the prize?',['A','B','C','No box satisfies this'],3,'In A all three are true; in B only C is true; in C none is true. Two truths are impossible.'],
 ['triple-divisibility','How many integers from 1 through 60 are divisible by 2, 3 OR 5?',[40,42,44,46],2,'30+20+12 −10−6−4 +2 = 44 by inclusion–exclusion.'],
 ['seating-restriction','Five people sit in a row. Ana and Bo must sit next to each other. How many seating orders are possible?',[24,48,60,96],1,'Treat Ana and Bo as one block: 4! orders, times 2 within the block = 48.'],
 ['least-multiple','What is the smallest positive integer that is a multiple of 6 and leaves remainder 1 when divided by 5 and by 7?',[36,42,66,126],0,'Numbers one above a multiple of 35 are 1,36,71,…; 36 is the first multiple of 6.'],
 ['subset-sum','Choose three DIFFERENT integers from 1,2,3,4,5,6. How many unordered choices sum to 10?',[2,3,4,5],1,'The choices are {1,3,6}, {1,4,5} and {2,3,5}.']
]),
group(15,[
 ['onto-three','How many 5-letter strings using A, B and C contain ALL THREE letters at least once?',[120,150,180,210],1,'Use inclusion–exclusion: 3^5 − 3×2^5 + 3 = 150.'],
 ['painted-four','A 4×4×4 cube is painted on all outer faces and split into unit cubes. How many unit cubes have paint on EXACTLY two faces?',[12,16,24,32],2,'Each of the 12 edges contributes two non-corner cubes: 24.'],
 ['derange-five','Five runners put their named bottles in five numbered slots, one each. How many arrangements put exactly ONE bottle in its own slot?',[20,40,45,60],2,'Choose the correct bottle in 5 ways, then derange the other four in 9 ways: 45.'],
 ['paths-middle','Move only RIGHT or UP from (0,0) to (4,4). How many routes AVOID (2,2)?',[24,30,34,36],2,'There are C(8,4)=70 total. The 6 routes to (2,2) and 6 after it give 36 via that point. 70−36=34.'],
 ['nonadjacent-three','Choose three seats from a row of eight so that no chosen seats are neighbours. How many choices are possible?',[10,16,20,24],2,'Reserve the two separating gaps, then choose three positions among six: C(6,3)=20.'],
 ['even-sum-subsets','How many subsets of {1,2,3,4,5,6}, INCLUDING the empty set, have an even sum?',[16,24,31,32],3,'Toggling membership of 1 pairs each even-sum subset with an odd-sum subset. Half of 2^6=64 are even.'],
 ['distinct-surjections','Four DIFFERENT balls go into three DIFFERENT boxes. Every box must receive at least one ball. How many assignments are possible?',[24,30,36,48],2,'3^4 − 3×2^4 + 3 = 36 assignments use all three boxes.'],
 ['same-colour-three','A bag has 5 red and 4 blue balls. Three are drawn without replacement. What is the chance all three have the same colour?',['1/6','1/4','5/21','2/7'],0,'Favourable groups: C(5,3)+C(4,3)=14; total C(9,3)=84. 14/84=1/6.']
])
];
const TOPUPS=[
group(1,[
 ['square-sides','A triangle has three sides. How many sides does a square have?',[3,4,5,6],1,'A square has four sides.'],
 ['count-b','How many Bs appear in AABBBABA?',[3,4,5,6],1,'Positions 3, 4, 5 and 7 are B: four in total.']
]),
group(2,[
 ['reverse-twelve','Reverse the order of the digits in 12. What number do you get?',[12,21,102,3],1,'The last digit becomes first: 21.'],
 ['next-ten','What comes next when counting upwards in tens? 15, 25, 35, ?',[40,45,50,55],1,'Add ten to 35 to get 45.']
]),
group(3,[
 ['twenty-four-clock','On a 24-hour clock, 13:00 is which time?',['1 am','1 pm','3 pm','11 pm'],1,'Subtract 12 from afternoon hours: 13:00 is 1 pm.'],
 ['earth-anagram','Which word uses exactly the same letters as EARTH?',['HEART','HEARD','HEATER','THERE'],0,'EARTH and HEART contain one each of A, E, H, R and T.']
]),
group(4,[
 ['queue-total','Sam has six people ahead and three behind in one queue. Including Sam, how many people are there?',[9,10,11,12],1,'Six ahead plus Sam plus three behind makes ten.'],
 ['leap-day','In a leap year, what date is day 60 if 1 January is day 1?',['28 February','29 February','1 March','2 March'],1,'January uses 31 days; the next 29 reach 29 February.']
]),
group(5,[
 ['committee','How many DIFFERENT letters occur more than once in COMMITTEE?',[2,3,4,5],1,'M, T and E are repeated: three different letters.'],
 ['months-alpha','Which month comes first alphabetically: June, July or August?',['June','July','August','They are tied'],2,'August starts with A, before J.']
]),
group(6,[
 ['hidden-number','Which word contains a number name as consecutive letters?',['STONE','CLOUD','RIVER','BRICK'],0,'ST-ONE contains ONE.'],
 ['two-digit-gap','What is the difference between the largest and smallest two-digit positive integers?',[88,89,90,99],1,'99 minus 10 equals 89.']
]),
group(7,[
 ['mean','What is the mean of 7, 9, 11 and 13?',[9,10,11,12],1,'Their sum is 40; divide by four to get 10.'],
 ['twice-same','A number plus itself, plus that same number again, totals 27. What is the number?',[3,6,9,13.5],2,'Three equal copies total 27, so each is 9.']
]),
group(8,[
 ['midnight','It is 23:50. What time will it be 95 minutes later?',['00:25','01:15','01:25','01:35'],2,'Ten minutes reach midnight, then 85 more minutes reach 01:25.'],
 ['fold-count','A sheet is folded in half three times, doubling the layers each time. How many layers result?',[3,6,8,9],2,'1 → 2 → 4 → 8 layers.']
]),
group(9,[
 ['two-taps','Tap A fills a tank in 4 hours and tap B in 6 hours. At constant rates, how long do both together take?',['2 hours','2 hours 24 minutes','2 hours 30 minutes','5 hours'],1,'Their combined rate is 1/4 + 1/6 = 5/12 tank per hour, so one tank takes 12/5 hours.'],
 ['average-speed','You travel 60 km at 30 km/h, then 60 km at 60 km/h. What is your average speed for the whole journey?',['40 km/h','45 km/h','50 km/h','60 km/h'],0,'120 km takes 2 + 1 = 3 hours. 120 ÷ 3 = 40 km/h.']
]),
group(10,[
 ['four-digits','How many four-digit numbers use 1, 3, 5 and 7 exactly once each?',[12,16,24,48],2,'There are 4 × 3 × 2 × 1 = 24 orders.'],
 ['weighted-average','Two test scores average 70. Adding a third score raises the average to 75. What is the third score?',[75,80,85,90],2,'The original total is 140; the new total is 225. The difference is 85.']
]),
group(11,[
 ['mirror-clock','A mirror image of an ordinary analogue clock appears to read 2:20. What is the actual time?',['9:20','9:40','10:20','10:40'],1,'Reflecting across 12–6 gives 11:60 − 2:20 = 9:40.'],
 ['three-dice-min','Three ordinary fair dice are rolled. What is the probability their total is exactly 3?',['1/18','1/36','1/108','1/216'],3,'Only (1,1,1) works, out of 6³ = 216 equally likely results.']
]),
group(12,[
 ['rectangle','A rectangle has perimeter 30 cm and area 50 cm². What is the difference between its side lengths?',['3 cm','5 cm','7 cm','10 cm'],1,'Sides 5 cm and 10 cm have sum 15 and product 50. Their difference is 5 cm.'],
 ['three-colours-socks','A drawer has plenty of red, blue and green socks. How many must you take blindly to guarantee THREE of one colour?',[5,6,7,9],2,'Six could be two of each colour. The seventh forces a third of some colour.']
]),
group(13,[
 ['exactly-two-fixed','Four different labelled items go into four matching labelled slots. How many arrangements have EXACTLY TWO items correctly placed?',[4,6,8,12],1,'Choose the two correct items in 6 ways; the other two must swap.'],
 ['last-nonzero','What is the last NONZERO digit of 5! (5×4×3×2×1)?',[1,2,4,6],1,'5! is 120, whose last nonzero digit is 2.']
]),
group(14,[
 ['impossible-multiple','How many positive integers are divisible by BOTH 3 and 4 but NOT by 6?',[0,1,6,'Infinitely many'],0,'A multiple of both 3 and 4 is a multiple of 12, hence also of 6.'],
 ['two-red-two-blue','A bag has 4 red and 4 blue counters. Four are drawn without replacement. What is the chance of exactly two of each colour?',['9/35','18/35','3/7','1/2'],1,'Choose 2 of each colour in 6×6=36 ways, out of C(8,4)=70: 18/35.']
]),
group(15,[
 ['balanced-brackets','How many strings of FOUR opening and FOUR closing brackets are balanced, with no prefix containing more closing than opening brackets?',[12,14,16,20],1,'The fourth Catalan number is C(8,4) − C(8,3) = 70 − 56 = 14.'],
 ['banana','How many DISTINCT six-letter arrangements can be made from all the letters of BANANA?',[30,60,90,120],1,'Divide 6! by 3! for the three As and by 2! for the two Ns: 60.']
])
];
export const EXTRA_QUESTIONS=FIRST_QUESTIONS.map((rows,i)=>[...rows,...TOPUPS[i]]);
