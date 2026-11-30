/**
 * KaihongCpp - 自动补全引擎
 * 1) 符号自动配对：输入 ( [ { " ' 自动补右半；退格时成对删除
 * 2) 代码自动补全：按当前标识符前缀，给出关键字/类型/内置函数/已声明标识符候选
 * 纯字符串处理，零 Kit 依赖。
 */

export class CompletionResult {
  text: string;
  cursor: number;
  handled: boolean;

  constructor(text: string, cursor: number, handled: boolean) {
    this.text = text;
    this.cursor = cursor;
    this.handled = handled;
  }
}

export class AutoComplete {
  private static readonly BASE_WORDS: string[] = [
    'int', 'char', 'float', 'double', 'void', 'long', 'short', 'const',
    'if', 'else', 'for', 'while', 'do', 'break', 'continue', 'return',
    'printf', 'puts', 'scanf', 'abs', 'pow', 'sqrt', 'strlen', 'max', 'min',
    'main', 'sizeof', 'struct'
  ];

  private static readonly PAIRS: string[] = ['(', '[', '{', '"', "'"];

  private static closeOf(ch: string): string {
    if (ch === '(') {
      return ')';
    }
    if (ch === '[') {
      return ']';
    }
    if (ch === '{') {
      return '}';
    }
    return ch;
  }

  private static isLetter(c: string): boolean {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c === '_';
  }

  private static isDigit(c: string): boolean {
    return c >= '0' && c <= '9';
  }

  private static isWord(c: string): boolean {
    return AutoComplete.isLetter(c) || AutoComplete.isDigit(c);
  }

  /** 输入事件后调用。oldText 是输入前文本，newText 是输入后文本，cursor 是输入后光标位置 */
  static onInput(oldText: string, newText: string, cursor: number, enabled: boolean): CompletionResult {
    if (!enabled) {
      return new CompletionResult(newText, cursor, false);
    }
    // 退格删除：若删掉的是成对符号的右半，则连同左半一起删
    if (newText.length === oldText.length - 1 && cursor > 0 && cursor < oldText.length) {
      const removed: string = oldText.charAt(cursor);
      const left: string = newText.charAt(cursor - 1);
      const isClose: boolean = removed === ')' || removed === ']' || removed === '}' || removed === '"' || removed === "'";
      if (isClose && AutoComplete.closeOf(left) === removed) {
        const updated: string = newText.substring(0, cursor - 1) + newText.substring(cursor);
        return new CompletionResult(updated, cursor - 1, true);
      }
    }
    if (newText.length !== oldText.length + 1 || cursor < 1 || cursor > newText.length) {
      return new CompletionResult(newText, cursor, false);
    }
    const typed: string = newText.charAt(cursor - 1);
    if (AutoComplete.PAIRS.indexOf(typed) < 0) {
      return new CompletionResult(newText, cursor, false);
    }
    // 字符/字符串里连续两个引号不补全（避免 '' 空字符被搞成 '''）
    const next: string = cursor < newText.length ? newText.charAt(cursor) : '';
    if (next === typed) {
      return new CompletionResult(newText, cursor, false);
    }
    const close: string = AutoComplete.closeOf(typed);
    const updated: string = newText.substring(0, cursor) + close + newText.substring(cursor);
    return new CompletionResult(updated, cursor, true);
  }

  /** 退格时若处于空配对符号中间，则成对删除 */
  static onBackspace(text: string, cursor: number, enabled: boolean): CompletionResult {
    if (!enabled || cursor < 1 || cursor >= text.length) {
      return new CompletionResult(text, cursor, false);
    }
    const left: string = text.charAt(cursor - 1);
    const right: string = text.charAt(cursor);
    if (AutoComplete.PAIRS.indexOf(left) >= 0 && right === AutoComplete.closeOf(left)) {
      const updated: string = text.substring(0, cursor - 1) + text.substring(cursor + 1);
      return new CompletionResult(updated, cursor - 1, true);
    }
    return new CompletionResult(text, cursor, false);
  }

  /** 当前光标前的未完成单词 */
  static currentPrefix(text: string, cursor: number): string {
    let i: number = cursor;
    while (i > 0 && AutoComplete.isWord(text.charAt(i - 1))) {
      i--;
    }
    return text.substring(i, cursor);
  }

  /** 候选词：基础词表 + 代码中出现过的标识符 */
  static suggestions(code: string, prefix: string, limit: number): string[] {
    const words: string[] = [];
    for (let i = 0; i < AutoComplete.BASE_WORDS.length; i++) {
      const w: string = AutoComplete.BASE_WORDS[i];
      if (words.indexOf(w) < 0) {
        words.push(w);
      }
    }
    let i: number = 0;
    while (i < code.length) {
      if (AutoComplete.isLetter(code.charAt(i))) {
        const start: number = i;
        i++;
        while (i < code.length && AutoComplete.isWord(code.charAt(i))) {
          i++;
        }
        const w: string = code.substring(start, i);
        if (w.length >= 2 && words.indexOf(w) < 0) {
          words.push(w);
        }
        continue;
      }
      i++;
    }
    const result: string[] = [];
    for (let j = 0; j < words.length && result.length < limit; j++) {
      const w: string = words[j];
      if (prefix.length === 0 || w.indexOf(prefix) === 0) {
        result.push(w);
      }
    }
    return result;
  }

  /** 用候选词替换光标前未完成的单词 */
  static applyWord(text: string, cursor: number, word: string): CompletionResult {
    let start: number = cursor;
    while (start > 0 && AutoComplete.isWord(text.charAt(start - 1))) {
      start--;
    }
    const updated: string = text.substring(0, start) + word + text.substring(cursor);
    return new CompletionResult(updated, start + word.length, true);
  }
}
