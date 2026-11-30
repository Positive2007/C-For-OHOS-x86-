/**
 * KaihongCpp - 语法高亮引擎
 * 纯字符串扫描，不依赖任何 Kit。逐行输出带颜色的文本片段，供 Text/Span 渲染。
 * 支持：关键字、类型、数字、字符串、字符、注释（单行/多行）、预处理指令、
 *       内置函数与用户函数名、宏名、运算符。
 */

export class HighlightToken {
  text: string;
  color: string;
  bold: boolean;

  constructor(text: string, color: string, bold: boolean) {
    this.text = text;
    this.color = color;
    this.bold = bold;
  }
}

export class HighlightLine {
  number: number;
  tokens: HighlightToken[];
  errorLine: boolean;

  constructor(number: number, tokens: HighlightToken[], errorLine: boolean) {
    this.number = number;
    this.tokens = tokens;
    this.errorLine = errorLine;
  }
}

export class HighlightPalette {
  keyword: string;
  typeName: string;
  number: string;
  string: string;
  character: string;
  comment: string;
  preproc: string;
  func: string;
  macro: string;
  normal: string;
  operator: string;
  lineNo: string;
  errorBg: string;

  constructor(keyword: string, typeName: string, number: string, string: string,
    character: string, comment: string, preproc: string, func: string,
    macro: string, normal: string, operator: string, lineNo: string, errorBg: string) {
    this.keyword = keyword;
    this.typeName = typeName;
    this.number = number;
    this.string = string;
    this.character = character;
    this.comment = comment;
    this.preproc = preproc;
    this.func = func;
    this.macro = macro;
    this.normal = normal;
    this.operator = operator;
    this.lineNo = lineNo;
    this.errorBg = errorBg;
  }

  static light(): HighlightPalette {
    return new HighlightPalette(
      '#A626A4', // keyword
      '#2185D0', // type
      '#986801', // number
      '#2E8B57', // string
      '#B8860B', // char
      '#909AA5', // comment
      '#C678DD', // preproc
      '#4078F2', // func
      '#C18401', // macro
      '#24292E', // normal
      '#383A42', // operator
      '#A0A8B5', // line no
      '#FFF0F0'  // error bg
    );
  }

  static dark(): HighlightPalette {
    return new HighlightPalette(
      '#C792EA', // keyword
      '#82AAFF', // type
      '#F78C6C', // number
      '#C3E88D', // string
      '#FFCB6B', // char
      '#6C7C89', // comment
      '#FF9DAC', // preproc
      '#82AAFF', // func
      '#FFCB6B', // macro
      '#EEFFFF', // normal
      '#A6ACCD', // operator
      '#5F6B7A', // line no
      '#3A2226'  // error bg
    );
  }
}

export class SyntaxHighlighter {
  private static readonly KEYWORDS: string[] = [
    'if', 'else', 'for', 'while', 'do', 'break', 'continue', 'return', 'switch',
    'case', 'default', 'goto', 'sizeof', 'struct', 'union', 'enum', 'typedef',
    'static', 'extern', 'register', 'volatile', 'inline', 'void'
  ];

  private static readonly TYPES: string[] = [
    'int', 'char', 'float', 'double', 'long', 'short', 'unsigned', 'signed',
    'const', 'bool', 'string'
  ];

  private static readonly BUILTINS: string[] = [
    'printf', 'puts', 'putchar', 'scanf', 'getchar', 'abs', 'labs', 'pow',
    'sqrt', 'strlen', 'max', 'min', 'swap', 'main'
  ];

  private static isLetter(c: string): boolean {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c === '_';
  }

  private static isDigit(c: string): boolean {
    return c >= '0' && c <= '9';
  }

  private static isWord(c: string): boolean {
    return SyntaxHighlighter.isLetter(c) || SyntaxHighlighter.isDigit(c);
  }

  private static contains(list: string[], word: string): boolean {
    for (let i = 0; i < list.length; i++) {
      if (list[i] === word) {
        return true;
      }
    }
    return false;
  }

  /**
   * 把一行切成 (文本, 颜色) 片段，相邻同色片段会合并以减少 Span 数量。
   * inBlockComment 用于在多行注释之间传递状态。
   */
  static tokenizeLine(line: string, palette: HighlightPalette, inBlockComment: boolean): HighlightToken[] {
    const out: HighlightToken[] = [];
    let inComment: boolean = inBlockComment;
    let i: number = 0;
    let plain: string = '';

    const flushPlain = (): void => {
      if (plain.length > 0) {
        out.push(new HighlightToken(plain, palette.normal, false));
        plain = '';
      }
    };
    const push = (text: string, color: string, bold: boolean): void => {
      flushPlain();
      if (out.length > 0 && out[out.length - 1].color === color && out[out.length - 1].bold === bold) {
        out[out.length - 1].text += text;
      } else {
        out.push(new HighlightToken(text, color, bold));
      }
    };

    // 预处理指令整行着色（允许行首空白）
    let firstNonSpace: number = 0;
    while (firstNonSpace < line.length && (line.charAt(firstNonSpace) === ' ' || line.charAt(firstNonSpace) === '\t')) {
      firstNonSpace++;
    }
    if (!inComment && firstNonSpace < line.length && line.charAt(firstNonSpace) === '#') {
      push(line, palette.preproc, false);
      return out;
    }

    while (i < line.length) {
      const c: string = line.charAt(i);
      const n: string = i + 1 < line.length ? line.charAt(i + 1) : '';

      if (inComment) {
        const end: number = line.indexOf('*/', i);
        if (end < 0) {
          push(line.substring(i), palette.comment, false);
          return out;
        }
        push(line.substring(i, end + 2), palette.comment, false);
        i = end + 2;
        inComment = false;
        continue;
      }

      // 单行注释
      if (c === '/' && n === '/') {
        push(line.substring(i), palette.comment, false);
        return out;
      }

      // 多行注释开始
      if (c === '/' && n === '*') {
        inComment = true;
        flushPlain();
        i += 2;
        continue;
      }

      // 字符串
      if (c === '"') {
        let j: number = i + 1;
        while (j < line.length) {
          const ch: string = line.charAt(j);
          if (ch === '\\') {
            j += 2;
            continue;
          }
          if (ch === '"') {
            j++;
            break;
          }
          j++;
        }
        push(line.substring(i, j), palette.string, false);
        i = j;
        continue;
      }

      // 字符常量
      if (c === "'") {
        let j: number = i + 1;
        while (j < line.length) {
          const ch: string = line.charAt(j);
          if (ch === '\\') {
            j += 2;
            continue;
          }
          if (ch === "'") {
            j++;
            break;
          }
          j++;
        }
        push(line.substring(i, j), palette.character, false);
        i = j;
        continue;
      }

      // 数字（含十六进制与小数）
      if (SyntaxHighlighter.isDigit(c) || (c === '.' && SyntaxHighlighter.isDigit(n))) {
        let j: number = i;
        if (c === '0' && (n === 'x' || n === 'X')) {
          j = i + 2;
          while (j < line.length && ((line.charAt(j) >= '0' && line.charAt(j) <= '9') ||
            (line.charAt(j) >= 'a' && line.charAt(j) <= 'f') ||
            (line.charAt(j) >= 'A' && line.charAt(j) <= 'F'))) {
            j++;
          }
        } else {
          while (j < line.length && ((line.charAt(j) >= '0' && line.charAt(j) <= '9') || line.charAt(j) === '.')) {
            j++;
          }
        }
        push(line.substring(i, j), palette.number, false);
        i = j;
        continue;
      }

      // 标识符
      if (SyntaxHighlighter.isLetter(c)) {
        let j: number = i + 1;
        while (j < line.length && SyntaxHighlighter.isWord(line.charAt(j))) {
          j++;
        }
        const word: string = line.substring(i, j);
        let k: number = j;
        while (k < line.length && (line.charAt(k) === ' ' || line.charAt(k) === '\t')) {
          k++;
        }
        if (SyntaxHighlighter.contains(SyntaxHighlighter.KEYWORDS, word)) {
          push(word, palette.keyword, true);
        } else if (SyntaxHighlighter.contains(SyntaxHighlighter.TYPES, word)) {
          push(word, palette.typeName, true);
        } else if (SyntaxHighlighter.contains(SyntaxHighlighter.BUILTINS, word) ||
          (k < line.length && line.charAt(k) === '(')) {
          push(word, palette.func, false);
        } else {
          let upper: boolean = word.length > 1;
          for (let m = 0; m < word.length; m++) {
            const ch: string = word.charAt(m);
            if (!(ch >= 'A' && ch <= 'Z') && ch !== '_' && !SyntaxHighlighter.isDigit(ch)) {
              upper = false;
            }
          }
          if (upper) {
            push(word, palette.macro, false);
          } else {
            plain += word;
          }
        }
        i = j;
        continue;
      }

      // 运算符与标点
      if ('+-*/%=<>!~&|^?:(){}[],;.'.indexOf(c) >= 0) {
        push(c, palette.operator, false);
      } else {
        plain += c;
      }
      i++;
    }
    flushPlain();
    return out;
  }

  /** 整段代码高亮，errorLines 里的行号会用错误底色标出 */
  static highlight(code: string, palette: HighlightPalette, errorLines: number[]): HighlightLine[] {
    const result: HighlightLine[] = [];
    const lines: string[] = code.split('\n');
    let inComment: boolean = false;
    for (let i = 0; i < lines.length; i++) {
      const tokens: HighlightToken[] = SyntaxHighlighter.tokenizeLine(lines[i], palette, inComment);
      // 更新块注释状态：统计这一行里未闭合的 /* */
      let p: number = 0;
      while (p < lines[i].length) {
        const open: number = lines[i].indexOf('/*', p);
        const close: number = lines[i].indexOf('*/', p);
        if (open < 0) {
          break;
        }
        if (close >= 0 && close < open) {
          p = close + 2;
          continue;
        }
        inComment = true;
        const end: number = lines[i].indexOf('*/', open + 2);
        if (end >= 0) {
          inComment = false;
          p = end + 2;
        } else {
          p = lines[i].length;
        }
      }
      const isError: boolean = errorLines.indexOf(i + 1) >= 0;
      result.push(new HighlightLine(i + 1, tokens, isError));
    }
    return result;
  }
}
