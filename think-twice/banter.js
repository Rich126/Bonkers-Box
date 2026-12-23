/* Original, family-friendly quizmaster patter. Shared by the whole room. */
(function(root){'use strict';
const pair=(en,es)=>({en,es});
const rounds=[
 pair('One down! Be honest: clever deduction, or did your thumb get lucky?','¡Una menos! Confesad: ¿deducción brillante o suerte con el dedo?'),
 pair('Anyone already saying “I knew that”? Wonderful. Next time, tell the answer button.','¿Alguien está diciendo «lo sabía»? Estupendo. La próxima vez, que se entere el botón.'),
 pair('You may consult your brain. Please check it is switched on first.','Podéis consultar al cerebro. Comprobad primero que esté encendido.'),
 pair('Hands up if you changed the right answer to a wrong one. A bold strategy.','Que levante la mano quien cambió una respuesta correcta por una incorrecta. Una estrategia atrevida.'),
 pair('Are we thinking twice, or just staring at the same answer for longer?','¿Estamos pensando dos veces o mirando la misma respuesta durante más tiempo?'),
 pair('A quick confidence check: still a genius, or are we blaming the lighting?','Comprobación rápida: ¿seguís siendo unos genios o ya le echamos la culpa a la iluminación?'),
 pair('Half-time is approaching. Your brain has requested an orange slice and a pep talk.','Se acerca el descanso. Vuestro cerebro ha pedido un gajo de naranja y unas palabras de ánimo.'),
 pair('That thoughtful silence is lovely. I assume it is thoughtful.','Qué bonito silencio de concentración. Supongo que es de concentración.'),
 pair('We are turning the difficulty up one notch. The confidence can stay where it is.','Subimos la dificultad un punto. La confianza puede quedarse donde está.'),
 pair('Read the next one all the way through. The last sentence has been looking suspicious.','Leed la siguiente hasta el final. La última frase tiene cara de sospechosa.'),
 pair('Four answers to choose from. Sadly, “I would like an easier question” is not one of them.','Cuatro respuestas para elegir. Por desgracia, «quiero una pregunta más fácil» no es una de ellas.'),
 pair('Who is still calmly calculating, and who is negotiating with the screen?','¿Quién sigue calculando tranquilamente y quién está negociando con la pantalla?'),
 pair('Two questions to go. This is an excellent time to stop overthinking the warm-up.','Quedan dos preguntas. Es un buen momento para dejar de darle vueltas al calentamiento.'),
 pair('The final question next. Take a breath; the phone has not got any heavier.','Ahora viene la última. Respirad: el móvil no pesa más que antes.'),
 pair('Fifteen questions done. Your brain may now return to remembering where you left your keys.','Quince preguntas terminadas. El cerebro ya puede volver a recordar dónde dejasteis las llaves.')
];
const endings={
 void:pair('We are putting that question in a drawer marked “absolutely not”. Lives safe; dignity negotiable.','Guardamos esa pregunta en el cajón de «de ninguna manera». Vidas a salvo; la dignidad es negociable.'),
 all_out:pair('The questions have won this one. Shall we tell everyone we were just testing the buttons?','Esta vez han ganado las preguntas. ¿Decimos que solo estábamos probando los botones?'),
 ended:pair('The host has called time. A beautifully efficient way to avoid the next question.','El anfitrión ha dado por terminada la partida. Una forma muy eficaz de evitar la siguiente pregunta.'),
 complete:pair('A round of applause for our champion! Please use your powers responsibly in the next family argument.','¡Un aplauso para la persona campeona! Usa tus poderes con responsabilidad en la próxima discusión familiar.')
};
const sweeps=[
 pair('Everybody got it! Was that teamwork, or should I check the seating plan?','¡Todos habéis acertado! ¿Trabajo en equipo o debería revisar los asientos?'),
 pair('A clean sweep. Look pleased, but leave a little room for the next question.','Pleno de aciertos. Alegraos, pero dejad un poco de confianza para la siguiente.')
];
function line(state,locale='en'){
 const r=state?.room;if(!r||!['reveal','finished'].includes(r.phase)||r.question_index<0)return '';
 let out;if(r.phase==='finished'&&r.end_reason==='ended')out=endings.ended;else if(r.voided)out=endings.void;else if(r.phase==='finished')out=endings[r.end_reason]||endings.complete;
 else if(r.all_missed)out=pair('Even the question looked surprised by that. Everybody stays in; let us try another.','Hasta la pregunta se ha sorprendido. Seguís todos; probemos con otra.');
 else if(r.tie_break_pending||r.tie_break)out=pair('Still more than one of you? Right, the questions are taking the gloves off.','¿Todavía sois más de uno? Bien, las preguntas se van a poner serias.');
 else{const answered=(state.players||[]).filter(p=>p.status);const clean=answered.length>0&&answered.every(p=>p.status==='correct');
 out=clean&&r.question_index%3===1?sweeps[(r.game_no-1)%sweeps.length]:rounds[Math.min(14,r.question_index)];}
 return out[locale==='es'?'es':'en'];
}
const api={line};if(typeof module==='object'&&module.exports)module.exports=api;else root.ThinkTwiceBanter=api;
})(typeof window==='object'?window:globalThis);
