// THIS IS AN APHELION UI FILE
import type { Personality } from '../../types';

/** What the page asks, and the personalities that answer it, by name. */
const QUESTIONS: [question: string, answers: string[]][] = [
  ['Do you drink?', ['Bibulous', 'Teetotaler']],
  ['How do you eat?', ['Gourmand', 'Ascetic']],
  [
    'Which animals do you like?',
    ['Animal Friend', 'Cat Person', 'Dog Person', 'Animal Averse'],
  ],
  ['Do you make things up?', ['Creative', 'Unimaginative']],
  ['Do you read?', ['Erudite', 'Uneducated']],
  [
    'How do you take to hard work?',
    ['Athletic', 'Industrious', 'Diligent', 'Lazy'],
  ],
  ['How do you decide?', ['Analytical', 'Impulsive']],
  ['Do you like company?', ['Extroverted', 'Introverted']],
  [
    'What are people like?',
    ['Compassionate', 'Empathetic', 'Misanthropic', 'Callous'],
  ],
  ['How are you in a crisis?', ['Brave', 'Cowardly', 'Paranoid']],
  ['How will it turn out?', ['Hopeful', 'Pessimistic']],
  ['How long do you stay upset?', ['Resilient', 'Brooding']],
  ['How hard do things hit you?', ['Apathetic', 'Sensitive']],
  ['What do you owe the company?', ['Loyal', 'Disillusioned']],
];

/** Every question with its answers. Whatever none of them asks about, new personalities too, goes under the last. */
export function askQuestions(personalities: Personality[]) {
  const others = new Map(
    personalities.map((personality) => [personality.name, personality]),
  );
  const asked = QUESTIONS.map(([question, names]) => {
    const answers: Personality[] = [];
    for (const name of names) {
      const personality = others.get(name);
      if (personality) {
        answers.push(personality);
        others.delete(name);
      }
    }
    return { question, answers };
  });
  asked.push({ question: 'Anything else?', answers: [...others.values()] });
  return asked.filter(({ answers }) => answers.length);
}
