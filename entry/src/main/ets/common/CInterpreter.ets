/**
 * KaihongCpp - C 子集解释器（纯 ArkTS 实现，零 Kit 依赖）
 * 支持：变量声明、算术/比较/逻辑/位运算、printf/puts、if/else、for/while/do、函数、return、
 *       数组、++/--、复合赋值、break/continue、单双行注释。
 * 交互输入：scanf（%d/%f/%s/%c，支持 &变量 取地址）、getchar；输入由 UI 通过 setInput 注入。
 * 设计：词法分析 -> 递归下降解析成 AST -> 树遍历执行；带步数上限防死循环。
 */

// ===================== 值 =====================
export class CValue {
  static readonly NUM: number = 0;
  static readonly STR: number = 1;
  static readonly ARR: number = 2;
  kind: number;
  num: number;
  str: string;
  arr: number[];

  constructor(kind: number, num: number, str: string, arr: number[]) {
    this.kind = kind;
    this.num = num;
    this.str = str;
    this.arr = arr;
  }

  static fromNum(n: number): CValue {
    return new CValue(CValue.NUM, n, '', []);
  }

  static fromStr(s: string): CValue {
    return new CValue(CValue.STR, 0, s, []);
  }

  static fromArr(a: number[]): CValue {
    return new CValue(CValue.ARR, 0, '', a);
  }

  toNumber(): number {
    if (this.kind === CValue.NUM) {
      return this.num;
    }
    if (this.kind === CValue.STR) {
      const n: number = Number(this.str);
      return isNaN(n) ? 0 : n;
    }
    return this.arr.length;
  }

  display(): string {
    if (this.kind === CValue.STR) {
      return this.str;
    }
    if (this.kind === CValue.ARR) {
      return '[' + this.arr.join(', ') + ']';
    }
    if (Number.isInteger(this.num)) {
      return this.num.toFixed(0);
    }
    return this.num.toFixed(6).replace(/0+$/, '').replace(/\.$/, '');
  }
}

// ===================== Token =====================
export class CToken {
  type: string;
  text: string;
  constructor(type: string, text: string) {
    this.type = type;
    this.text = text;
  }
}

// ===================== 词法分析 =====================
export class CLexer {
  private src: string;
  private pos: number;

  constructor(src: string) {
    this.src = src;
    this.pos = 0;
  }

  tokenize(): CToken[] {
    const out: CToken[] = [];
    const multi: string[] = ['==', '!=', '<=', '>=', '&&', '||', '<<', '>>', '++', '--', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^='];
    const single: string = '+-*/%=<>!~&|^?:(){}[],;.';
    while (this.pos < this.src.length) {
      const c: string = this.src.charAt(this.pos);
      // 空白
      if (c === ' ' || c === '\t' || c === '\r' || c === '\n') {
        this.pos++;
        continue;
      }
      // 预处理指令（#include / #define 等）：整行跳过
      if (c === '#') {
        while (this.pos < this.src.length && this.src.charAt(this.pos) !== '\n') {
          this.pos++;
        }
        continue;
      }
      // 注释
      if (c === '/' && this.src.charAt(this.pos + 1) === '/') {
        while (this.pos < this.src.length && this.src.charAt(this.pos) !== '\n') {
          this.pos++;
        }
        continue;
      }
      if (c === '/' && this.src.charAt(this.pos + 1) === '*') {
        this.pos += 2;
        while (this.pos + 1 < this.src.length && !(this.src.charAt(this.pos) === '*' && this.src.charAt(this.pos + 1) === '/')) {
          this.pos++;
        }
        this.pos += 2;
        continue;
      }
      // 数字
      if (c >= '0' && c <= '9') {
        let num: string = '';
        while (this.pos < this.src.length && ((this.src.charAt(this.pos) >= '0' && this.src.charAt(this.pos) <= '9') || this.src.charAt(this.pos) === '.')) {
          num += this.src.charAt(this.pos);
          this.pos++;
        }
        out.push(new CToken('num', num));
        continue;
      }
      // 字符串
      if (c === '"') {
        this.pos++;
        let s: string = '';
        while (this.pos < this.src.length && this.src.charAt(this.pos) !== '"') {
          let ch: string = this.src.charAt(this.pos);
          if (ch === '\\' && this.pos + 1 < this.src.length) {
            this.pos++;
            const e: string = this.src.charAt(this.pos);
            if (e === 'n') { ch = '\n'; }
            else if (e === 't') { ch = '\t'; }
            else if (e === 'r') { ch = '\r'; }
            else if (e === '0') { ch = '\0'; }
            else if (e === '\\') { ch = '\\'; }
            else if (e === '"') { ch = '"'; }
            else { ch = e; }
          }
          s += ch;
          this.pos++;
        }
        this.pos++;
        out.push(new CToken('str', s));
        continue;
      }
      // 字符
      if (c === "'") {
        this.pos++;
        let ch: string = '';
        if (this.pos < this.src.length && this.src.charAt(this.pos) === '\\' && this.pos + 1 < this.src.length) {
          this.pos++;
          const e: string = this.src.charAt(this.pos);
          if (e === 'n') { ch = '\n'; }
          else if (e === 't') { ch = '\t'; }
          else if (e === '0') { ch = '\0'; }
          else { ch = e; }
          this.pos++;
        } else if (this.pos < this.src.length) {
          ch = this.src.charAt(this.pos);
          this.pos++;
        }
        this.pos++;
        out.push(new CToken('char', ch));
        continue;
      }
      // 标识符 / 关键字
      if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c === '_') {
        let w: string = '';
        while (this.pos < this.src.length) {
          const d: string = this.src.charAt(this.pos);
          if ((d >= 'a' && d <= 'z') || (d >= 'A' && d <= 'Z') || (d >= '0' && d <= '9') || d === '_') {
            w += d;
            this.pos++;
          } else {
            break;
          }
        }
        const kws: string[] = ['int', 'char', 'float', 'double', 'long', 'short', 'void', 'const', 'if', 'else', 'for', 'while', 'do', 'return', 'break', 'continue', 'sizeof', 'signed', 'unsigned', 'struct'];
        out.push(new CToken(kws.indexOf(w) >= 0 ? 'kw' : 'ident', w));
        continue;
      }
      // 多字符运算符
      let matched: boolean = false;
      for (let i: number = 0; i < multi.length; i++) {
        const op: string = multi[i];
        if (this.src.substr(this.pos, op.length) === op) {
          out.push(new CToken('op', op));
          this.pos += op.length;
          matched = true;
          break;
        }
      }
      if (matched) {
        continue;
      }
      // 单字符
      if (single.indexOf(c) >= 0) {
        out.push(new CToken('punc', c));
        this.pos++;
        continue;
      }
      throw new Error('无法识别的字符: ' + c + ' (位置 ' + this.pos + ')');
    }
    out.push(new CToken('eof', ''));
    return out;
  }
}

// ===================== AST 表达式 =====================
export class CExpr {
  kind: string;
  n: number;        // num 值 / 一元二元运算符编号 / 数组标志
  s: string;        // str 值 / 变量名 / 函数名 / 运算符文本
  left: CExpr | null;
  right: CExpr | null;
  third: CExpr | null;
  args: CExpr[];

  constructor(kind: string) {
    this.kind = kind;
    this.n = 0;
    this.s = '';
    this.left = null;
    this.right = null;
    this.third = null;
    this.args = [];
  }
}

// ===================== AST 语句 =====================
export class CStmt {
  kind: string;
  s: string;        // 声明类型/函数名
  name: string;     // 变量名/函数名
  e1: CExpr | null;
  e2: CExpr | null;
  e3: CExpr | null;
  body: CStmt[];
  elseBody: CStmt[];
  params: string[];

  constructor(kind: string) {
    this.kind = kind;
    this.s = '';
    this.name = '';
    this.e1 = null;
    this.e2 = null;
    this.e3 = null;
    this.body = [];
    this.elseBody = [];
    this.params = [];
  }
}

// ===================== 递归下降解析器 =====================
export class CParser {
  private toks: CToken[];
  private i: number;
  private funcs: Map<string, CStmt>;

  constructor(toks: CToken[]) {
    this.toks = toks;
    this.i = 0;
    this.funcs = new Map<string, CStmt>();
  }

  getFunctions(): Map<string, CStmt> {
    return this.funcs;
  }

  private peek(): CToken {
    return this.toks[this.i];
  }

  private at(text: string): boolean {
    return this.peek().text === text;
  }

  private take(): CToken {
    const t: CToken = this.toks[this.i];
    this.i++;
    return t;
  }

  private expect(text: string): void {
    if (!this.at(text)) {
      throw new Error('语法错误: 期望 "' + text + '",实际是 "' + this.peek().text + '"');
    }
    this.take();
  }

  parseProgram(): CStmt[] {
    const list: CStmt[] = [];
    while (this.peek().type !== 'eof') {
      list.push(this.parseStatement());
    }
    return list;
  }

  private isType(t: CToken): boolean {
    return t.type === 'kw' && (t.text === 'int' || t.text === 'char' || t.text === 'float' || t.text === 'double' || t.text === 'long' || t.text === 'short' || t.text === 'void' || t.text === 'const' || t.text === 'signed' || t.text === 'unsigned');
  }

  private parseStatement(): CStmt {
    const t: CToken = this.peek();
    // 函数定义：类型 ident ( ... ) { ... }
    if (this.isType(t) && this.toks[this.i + 1].type === 'ident' && this.toks[this.i + 2].text === '(') {
      return this.parseFunction();
    }
    // 变量声明
    if (this.isType(t)) {
      return this.parseDecl();
    }
    if (t.text === '{') {
      return this.parseBlock();
    }
    if (t.text === 'if') {
      return this.parseIf();
    }
    if (t.text === 'for') {
      return this.parseFor();
    }
    if (t.text === 'while') {
      return this.parseWhile();
    }
    if (t.text === 'do') {
      return this.parseDoWhile();
    }
    if (t.text === 'return') {
      this.take();
      const st: CStmt = new CStmt('return');
      if (!this.at(';')) {
        st.e1 = this.parseExpression();
      }
      this.expect(';');
      return st;
    }
    if (t.text === 'break') {
      this.take();
      this.expect(';');
      return new CStmt('break');
    }
    if (t.text === 'continue') {
      this.take();
      this.expect(';');
      return new CStmt('continue');
    }
    if (t.text === ';') {
      this.take();
      return new CStmt('empty');
    }
    // 表达式语句
    const st: CStmt = new CStmt('expr');
    st.e1 = this.parseExpression();
    this.expect(';');
    return st;
  }

  private parseFunction(): CStmt {
    this.take(); // 返回类型
    const name: string = this.take().text;
    this.expect('(');
    const fn: CStmt = new CStmt('func');
    fn.name = name;
    if (!this.at(')')) {
      while (true) {
        // 跳过参数类型
        while (this.isType(this.peek())) {
          this.take();
        }
        const pname: string = this.take().text;
        fn.params.push(pname);
        if (this.at('[')) {
          this.take();
          this.take();
          this.expect(']');
        }
        if (this.at(',')) {
          this.take();
          continue;
        }
        break;
      }
    }
    this.expect(')');
    fn.body = this.parseBlock().body;
    this.funcs.set(name, fn);
    return fn;
  }

  private parseDecl(): CStmt {
    const typeName: string = this.take().text;
    const st: CStmt = new CStmt('decl');
    st.s = typeName;
    // 支持多个声明 int a=1, b=2;
    while (true) {
      const name: string = this.take().text;
      const one: CStmt = new CStmt('declOne');
      one.s = typeName;
      one.name = name;
      // 数组
      if (this.at('[')) {
        this.take();
        if (!this.at(']')) {
          one.e2 = this.parseExpression();
        }
        this.expect(']');
        one.e1 = null;
      }
      if (this.at('=')) {
        this.take();
        if (this.at('{')) {
          this.take();
          const init: CExpr = new CExpr('arrinit');
          while (!this.at('}')) {
            init.args.push(this.parseExpression());
            if (this.at(',')) {
              this.take();
            }
          }
          this.expect('}');
          one.e3 = init;
        } else {
          one.e1 = this.parseExpression();
        }
      }
      st.body.push(one);
      if (this.at(',')) {
        this.take();
        continue;
      }
      break;
    }
    this.expect(';');
    return st;
  }

  private parseBlock(): CStmt {
    this.expect('{');
    const st: CStmt = new CStmt('block');
    while (!this.at('}') && this.peek().type !== 'eof') {
      st.body.push(this.parseStatement());
    }
    this.expect('}');
    return st;
  }

  private parseIf(): CStmt {
    this.take(); // if
    this.expect('(');
    const st: CStmt = new CStmt('if');
    st.e1 = this.parseExpression();
    this.expect(')');
    st.body.push(this.parseOneStatement());
    if (this.at('else')) {
      this.take();
      st.elseBody.push(this.parseOneStatement());
    }
    return st;
  }

  private parseFor(): CStmt {
    this.take();
    this.expect('(');
    const st: CStmt = new CStmt('for');
    if (!this.at(';')) {
      const first: CStmt = this.isType(this.peek()) ? this.parseDecl() : this.parseSimpleExprStmt();
      st.body.push(first);
    } else {
      this.take();
      st.body.push(new CStmt('empty'));
    }
    if (!this.at(';')) {
      st.e1 = this.parseExpression();
    }
    this.expect(';');
    if (!this.at(')')) {
      st.e2 = this.parseExpression();
    }
    this.expect(')');
    const loop: CStmt = this.parseOneStatement();
    st.elseBody.push(loop);
    return st;
  }

  private parseWhile(): CStmt {
    this.take();
    this.expect('(');
    const st: CStmt = new CStmt('while');
    st.e1 = this.parseExpression();
    this.expect(')');
    st.elseBody.push(this.parseOneStatement());
    return st;
  }

  private parseDoWhile(): CStmt {
    this.take();
    const st: CStmt = new CStmt('dowhile');
    st.elseBody.push(this.parseOneStatement());
    this.expect('while');
    this.expect('(');
    st.e1 = this.parseExpression();
    this.expect(')');
    this.expect(';');
    return st;
  }

  private parseSimpleExprStmt(): CStmt {
    const st: CStmt = new CStmt('expr');
    st.e1 = this.parseExpression();
    this.expect(';');
    return st;
  }

  private parseOneStatement(): CStmt {
    const t: CToken = this.peek();
    if (t.text === '{') {
      return this.parseBlock();
    }
    // if/for/while/do 需要复用 parseStatement
    if (t.text === 'if' || t.text === 'for' || t.text === 'while' || t.text === 'do' || t.text === 'return' || t.text === 'break' || t.text === 'continue' || t.text === ';' || this.isType(t)) {
      return this.parseStatement();
    }
    return this.parseSimpleExprStmt();
  }

  // ---------- 表达式 ----------
  parseExpression(): CExpr {
    return this.parseAssign();
  }

  private parseAssign(): CExpr {
    const left: CExpr = this.parseOr();
    const ops: string[] = ['=', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^='];
    if (ops.indexOf(this.peek().text) >= 0) {
      const op: string = this.take().text;
      const right: CExpr = this.parseAssign();
      const e: CExpr = new CExpr('assign');
      e.s = op;
      e.left = left;
      e.right = right;
      return e;
    }
    return left;
  }

  private parseOr(): CExpr {
    let e: CExpr = this.parseAnd();
    while (this.at('||')) {
      this.take();
      const r: CExpr = this.parseAnd();
      const n: CExpr = new CExpr('bin');
      n.s = '||';
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseAnd(): CExpr {
    let e: CExpr = this.parseBitOr();
    while (this.at('&&')) {
      this.take();
      const r: CExpr = this.parseBitOr();
      const n: CExpr = new CExpr('bin');
      n.s = '&&';
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseBitOr(): CExpr {
    let e: CExpr = this.parseBitXor();
    while (this.at('|')) {
      this.take();
      const r: CExpr = this.parseBitXor();
      const n: CExpr = new CExpr('bin');
      n.s = '|';
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseBitXor(): CExpr {
    let e: CExpr = this.parseBitAnd();
    while (this.at('^')) {
      this.take();
      const r: CExpr = this.parseBitAnd();
      const n: CExpr = new CExpr('bin');
      n.s = '^';
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseBitAnd(): CExpr {
    let e: CExpr = this.parseEq();
    while (this.at('&')) {
      this.take();
      const r: CExpr = this.parseEq();
      const n: CExpr = new CExpr('bin');
      n.s = '&';
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseEq(): CExpr {
    let e: CExpr = this.parseRel();
    while (this.at('==') || this.at('!=')) {
      const op: string = this.take().text;
      const r: CExpr = this.parseRel();
      const n: CExpr = new CExpr('bin');
      n.s = op;
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseRel(): CExpr {
    let e: CExpr = this.parseShift();
    while (this.at('<') || this.at('>') || this.at('<=') || this.at('>=')) {
      const op: string = this.take().text;
      const r: CExpr = this.parseShift();
      const n: CExpr = new CExpr('bin');
      n.s = op;
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseShift(): CExpr {
    let e: CExpr = this.parseAdd();
    while (this.at('<<') || this.at('>>')) {
      const op: string = this.take().text;
      const r: CExpr = this.parseAdd();
      const n: CExpr = new CExpr('bin');
      n.s = op;
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseAdd(): CExpr {
    let e: CExpr = this.parseMul();
    while (this.at('+') || this.at('-')) {
      const op: string = this.take().text;
      const r: CExpr = this.parseMul();
      const n: CExpr = new CExpr('bin');
      n.s = op;
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseMul(): CExpr {
    let e: CExpr = this.parseUnary();
    while (this.at('*') || this.at('/') || this.at('%')) {
      const op: string = this.take().text;
      const r: CExpr = this.parseUnary();
      const n: CExpr = new CExpr('bin');
      n.s = op;
      n.left = e;
      n.right = r;
      e = n;
    }
    return e;
  }

  private parseUnary(): CExpr {
    const t: CToken = this.peek();
    if (t.text === '&' || t.text === '*' || t.text === '!' || t.text === '-' || t.text === '+' || t.text === '~' || t.text === '++' || t.text === '--') {
      const op: string = this.take().text;
      const e: CExpr = new CExpr('unary');
      e.s = op;
      e.left = this.parseUnary();
      return e;
    }
    return this.parsePostfix();
  }

  private parsePostfix(): CExpr {
    let e: CExpr = this.parsePrimary();
    while (true) {
      if (this.at('(')) {
        this.take();
        const call: CExpr = new CExpr('call');
        call.s = e.s;
        while (!this.at(')')) {
          call.args.push(this.parseExpression());
          if (this.at(',')) {
            this.take();
          }
        }
        this.expect(')');
        e = call;
      } else if (this.at('[')) {
        this.take();
        const idx: CExpr = new CExpr('index');
        idx.s = e.s;
        idx.left = this.parseExpression();
        this.expect(']');
        e = idx;
      } else if (this.at('++') || this.at('--')) {
        const op: string = this.take().text;
        const inc: CExpr = new CExpr('postinc');
        inc.s = op;
        inc.left = e;
        e = inc;
      } else {
        break;
      }
    }
    return e;
  }

  private parsePrimary(): CExpr {
    const t: CToken = this.take();
    if (t.type === 'num') {
      const e: CExpr = new CExpr('num');
      e.n = Number(t.text);
      return e;
    }
    if (t.type === 'str') {
      const e: CExpr = new CExpr('str');
      e.s = t.text;
      return e;
    }
    if (t.type === 'char') {
      const e: CExpr = new CExpr('num');
      e.n = t.text.charCodeAt(0);
      return e;
    }
    if (t.text === '(') {
      const e: CExpr = this.parseExpression();
      this.expect(')');
      return e;
    }
    if (t.type === 'ident') {
      const e: CExpr = new CExpr('var');
      e.s = t.text;
      return e;
    }
    throw new Error('表达式语法错误: 意外的 "' + t.text + '"');
  }
}

// ===================== 运行环境 =====================
class CEnv {
  vars: Map<string, CValue>;
  parent: CEnv | null;

  constructor(parent: CEnv | null) {
    this.vars = new Map<string, CValue>();
    this.parent = parent;
  }

  get(name: string): CValue {
    let env: CEnv | null = this;
    while (env !== null) {
      const v: CValue | undefined = env.vars.get(name);
      if (v !== undefined) {
        return v;
      }
      env = env.parent;
    }
    return CValue.fromNum(0);
  }

  set(name: string, val: CValue): void {
    let env: CEnv | null = this;
    while (env !== null) {
      if (env.vars.has(name)) {
        env.vars.set(name, val);
        return;
      }
      env = env.parent;
    }
    this.vars.set(name, val);
  }

  define(name: string, val: CValue): void {
    this.vars.set(name, val);
  }
}

class CFlow {
  static readonly NORMAL: number = 0;
  static readonly BREAK: number = 1;
  static readonly CONTINUE: number = 2;
  static readonly RETURN: number = 3;
  type: number;
  value: CValue;
  constructor(type: number, value: CValue) {
    this.type = type;
    this.value = value;
  }
}

// ===================== 解释器 =====================
export class CInterpreter {
  private output: string;
  private funcs: Map<string, CStmt>;
  private env: CEnv;
  private steps: number;
  private maxSteps: number;
  private callDepth: number;
  private inputBuf: string;
  private inputPos: number;

  constructor() {
    this.output = '';
    this.funcs = new Map<string, CStmt>();
    this.env = new CEnv(null);
    this.steps = 0;
    this.maxSteps = 200000;
    this.callDepth = 0;
    this.inputBuf = '';
    this.inputPos = 0;
  }

  /** 由 UI 注入标准输入；多行输入用 \n 分隔，scanf/getchar 按顺序消费 */
  setInput(text: string): void {
    this.inputBuf = text;
    this.inputPos = 0;
  }

  private inputEOF(): boolean {
    return this.inputPos >= this.inputBuf.length;
  }

  private skipInputSpace(): void {
    while (!this.inputEOF()) {
      const ch: string = this.inputBuf.charAt(this.inputPos);
      if (ch === ' ' || ch === '\t' || ch === '\n' || ch === '\r' || ch === '\f' || ch === '\v') {
        this.inputPos++;
      } else {
        break;
      }
    }
  }

  /** 读取一个整数/浮点词（可含符号、小数点、指数） */
  private readInputNumber(): string {
    this.skipInputSpace();
    let s: string = '';
    while (!this.inputEOF()) {
      const ch: string = this.inputBuf.charAt(this.inputPos);
      if ('+-0123456789.eE'.indexOf(ch) >= 0) {
        s += ch;
        this.inputPos++;
      } else {
        break;
      }
    }
    return s;
  }

  /** 读取一个空白分隔的字符串 */
  private readInputWord(): string {
    this.skipInputSpace();
    let s: string = '';
    while (!this.inputEOF()) {
      const ch: string = this.inputBuf.charAt(this.inputPos);
      if (ch === ' ' || ch === '\t' || ch === '\n' || ch === '\r' || ch === '\f' || ch === '\v') {
        break;
      }
      s += ch;
      this.inputPos++;
    }
    return s;
  }

  /** 读取单个字符（含空白），用于 %c / getchar */
  private readInputChar(): string {
    if (this.inputEOF()) {
      return '';
    }
    const ch: string = this.inputBuf.charAt(this.inputPos);
    this.inputPos++;
    return ch;
  }

  run(src: string): string {
    this.output = '';
    this.steps = 0;
    this.callDepth = 0;
    this.inputPos = 0;
    this.env = new CEnv(null);
    this.funcs = new Map<string, CStmt>();
    const lexer: CLexer = new CLexer(src);
    const toks: CToken[] = lexer.tokenize();
    const parser: CParser = new CParser(toks);
    const program: CStmt[] = parser.parseProgram();
    this.funcs = parser.getFunctions();
    // 顶层语句（含 main 函数定义，函数定义本身跳过执行）
    this.execList(program, this.env);
    // 若有 main 函数则调用它
    const mainFn: CStmt | undefined = this.funcs.get('main');
    if (mainFn !== undefined) {
      const callEnv: CEnv = new CEnv(this.env);
      const saved: CEnv = this.env;
      this.env = callEnv;
      this.execList(mainFn.body, callEnv);
      this.env = saved;
    }
    return this.output;
  }

  private tick(): void {
    this.steps++;
    if (this.steps > this.maxSteps) {
      throw new Error('执行步数超限（可能死循环），已强制停止');
    }
  }

  private execList(list: CStmt[], env: CEnv): CFlow {
    for (let i: number = 0; i < list.length; i++) {
      const flow: CFlow = this.execStmt(list[i], env);
      if (flow.type !== CFlow.NORMAL) {
        return flow;
      }
    }
    return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
  }

  private execStmt(st: CStmt, env: CEnv): CFlow {
    this.tick();
    switch (st.kind) {
      case 'empty':
      case 'func':
        return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
      case 'block':
        return this.execList(st.body, new CEnv(env));
      case 'decl': {
        for (let i: number = 0; i < st.body.length; i++) {
          const one: CStmt = st.body[i];
          let val: CValue = CValue.fromNum(0);
          if (one.e3 !== null) {
            // 初始化列表 int a[] = {1,2,3}
            const vals: number[] = [];
            for (let k: number = 0; k < one.e3.args.length; k++) {
              vals.push(this.eval(one.e3.args[k], env).toNumber());
            }
            val = CValue.fromArr(vals);
          } else if (one.e2 !== null) {
            // 数组声明 int a[n]
            const n: number = Math.max(0, Math.floor(this.eval(one.e2, env).toNumber()));
            const arr: number[] = [];
            for (let k: number = 0; k < n; k++) {
              arr.push(0);
            }
            val = CValue.fromArr(arr);
          } else if (one.e1 !== null) {
            val = this.eval(one.e1, env);
            if (one.s === 'char' && val.kind === CValue.NUM) {
              val = CValue.fromNum(Math.floor(val.num));
            }
          }
          env.define(one.name, val);
        }
        return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
      }
      case 'expr':
        if (st.e1 !== null) {
          this.eval(st.e1, env);
        }
        return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
      case 'if': {
        const cond: CValue = st.e1 !== null ? this.eval(st.e1, env) : CValue.fromNum(0);
        if (cond.toNumber() !== 0) {
          return this.execStmt(st.body[0], env);
        }
        if (st.elseBody.length > 0) {
          return this.execStmt(st.elseBody[0], env);
        }
        return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
      }
      case 'for': {
        const loopEnv: CEnv = new CEnv(env);
        if (st.body.length > 0) {
          this.execStmt(st.body[0], loopEnv);
        }
        let guard: number = 0;
        while (true) {
          this.tick();
          if (st.e1 !== null && this.eval(st.e1, loopEnv).toNumber() === 0) {
            break;
          }
          const f: CFlow = this.execStmt(st.elseBody[0], loopEnv);
          if (f.type === CFlow.BREAK) {
            break;
          }
          if (f.type === CFlow.RETURN) {
            return f;
          }
          if (st.e2 !== null) {
            this.eval(st.e2, loopEnv);
          }
          guard++;
          if (guard > this.maxSteps) {
            throw new Error('循环次数超限，已强制停止');
          }
        }
        return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
      }
      case 'while': {
        let guard: number = 0;
        while (st.e1 !== null && this.eval(st.e1, env).toNumber() !== 0) {
          this.tick();
          const f: CFlow = this.execStmt(st.elseBody[0], env);
          if (f.type === CFlow.BREAK) {
            break;
          }
          if (f.type === CFlow.RETURN) {
            return f;
          }
          guard++;
          if (guard > this.maxSteps) {
            throw new Error('循环次数超限，已强制停止');
          }
        }
        return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
      }
      case 'dowhile': {
        let guard: number = 0;
        do {
          this.tick();
          const f: CFlow = this.execStmt(st.elseBody[0], env);
          if (f.type === CFlow.BREAK) {
            break;
          }
          if (f.type === CFlow.RETURN) {
            return f;
          }
          guard++;
          if (guard > this.maxSteps) {
            throw new Error('循环次数超限，已强制停止');
          }
        } while (st.e1 !== null && this.eval(st.e1, env).toNumber() !== 0);
        return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
      }
      case 'return': {
        const v: CValue = st.e1 !== null ? this.eval(st.e1, env) : CValue.fromNum(0);
        return new CFlow(CFlow.RETURN, v);
      }
      case 'break':
        return new CFlow(CFlow.BREAK, CValue.fromNum(0));
      case 'continue':
        return new CFlow(CFlow.CONTINUE, CValue.fromNum(0));
      default:
        return new CFlow(CFlow.NORMAL, CValue.fromNum(0));
    }
  }

  private eval(e: CExpr | null, env: CEnv): CValue {
    if (e === null) {
      return CValue.fromNum(0);
    }
    this.tick();
    switch (e.kind) {
      case 'num':
        return CValue.fromNum(e.n);
      case 'str':
        return CValue.fromStr(e.s);
      case 'var':
        return env.get(e.s);
      case 'arrinit': {
        const vals: number[] = [];
        for (let i: number = 0; i < e.args.length; i++) {
          vals.push(this.eval(e.args[i], env).toNumber());
        }
        return CValue.fromArr(vals);
      }
      case 'index': {
        const arr: CValue = env.get(e.s);
        const idx: number = Math.floor(e.left !== null ? this.eval(e.left, env).toNumber() : 0);
        if (arr.kind === CValue.ARR) {
          if (idx < 0 || idx >= arr.arr.length) {
            throw new Error('数组下标越界: ' + e.s + '[' + idx + ']');
          }
          return CValue.fromNum(arr.arr[idx]);
        }
        if (arr.kind === CValue.STR) {
          if (idx < 0 || idx >= arr.str.length) {
            return CValue.fromNum(0);
          }
          return CValue.fromNum(arr.str.charCodeAt(idx));
        }
        return CValue.fromNum(0);
      }
      case 'unary': {
        const v: CValue = e.left !== null ? this.eval(e.left, env) : CValue.fromNum(0);
        if (e.s === '!') {
          return CValue.fromNum(v.toNumber() === 0 ? 1 : 0);
        }
        if (e.s === '-') {
          return CValue.fromNum(-v.toNumber());
        }
        if (e.s === '+') {
          return CValue.fromNum(v.toNumber());
        }
        if (e.s === '~') {
          return CValue.fromNum(~Math.floor(v.toNumber()));
        }
        if (e.s === '++' || e.s === '--') {
          const delta: number = e.s === '++' ? 1 : -1;
          const old: number = v.toNumber();
          this.assignTo(e.left, CValue.fromNum(old + delta), env);
          return CValue.fromNum(old + delta);
        }
        return v;
      }
      case 'postinc': {
        const old: CValue = e.left !== null ? this.eval(e.left, env) : CValue.fromNum(0);
        const delta: number = e.s === '++' ? 1 : -1;
        this.assignTo(e.left, CValue.fromNum(old.toNumber() + delta), env);
        return old;
      }
      case 'assign': {
        const right: CValue = e.right !== null ? this.eval(e.right, env) : CValue.fromNum(0);
        let val: CValue = right;
        if (e.s !== '=') {
          const old: CValue = e.left !== null ? this.eval(e.left, env) : CValue.fromNum(0);
          const a: number = old.toNumber();
          const b: number = right.toNumber();
          if (e.s === '+=') { val = CValue.fromNum(a + b); }
          else if (e.s === '-=') { val = CValue.fromNum(a - b); }
          else if (e.s === '*=') { val = CValue.fromNum(a * b); }
          else if (e.s === '/=') { val = CValue.fromNum(b === 0 ? 0 : a / b); }
          else if (e.s === '%=') { val = CValue.fromNum(b === 0 ? 0 : a % b); }
          else if (e.s === '&=') { val = CValue.fromNum(Math.floor(a) & Math.floor(b)); }
          else if (e.s === '|=') { val = CValue.fromNum(Math.floor(a) | Math.floor(b)); }
          else if (e.s === '^=') { val = CValue.fromNum(Math.floor(a) ^ Math.floor(b)); }
        }
        this.assignTo(e.left, val, env);
        return val;
      }
      case 'bin': {
        // 短路求值
        if (e.s === '&&') {
          const l: CValue = e.left !== null ? this.eval(e.left, env) : CValue.fromNum(0);
          if (l.toNumber() === 0) {
            return CValue.fromNum(0);
          }
          const r: CValue = e.right !== null ? this.eval(e.right, env) : CValue.fromNum(0);
          return CValue.fromNum(r.toNumber() !== 0 ? 1 : 0);
        }
        if (e.s === '||') {
          const l: CValue = e.left !== null ? this.eval(e.left, env) : CValue.fromNum(0);
          if (l.toNumber() !== 0) {
            return CValue.fromNum(1);
          }
          const r: CValue = e.right !== null ? this.eval(e.right, env) : CValue.fromNum(0);
          return CValue.fromNum(r.toNumber() !== 0 ? 1 : 0);
        }
        const l: CValue = e.left !== null ? this.eval(e.left, env) : CValue.fromNum(0);
        const r: CValue = e.right !== null ? this.eval(e.right, env) : CValue.fromNum(0);
        return this.binaryOp(e.s, l, r);
      }
      case 'call':
        return this.evalCall(e, env);
      default:
        return CValue.fromNum(0);
    }
  }

  private binaryOp(op: string, l: CValue, r: CValue): CValue {
    // 字符串拼接（printf 之外，如 strcat 简化场景）
    if (op === '+' && (l.kind === CValue.STR || r.kind === CValue.STR)) {
      return CValue.fromStr(l.display() + r.display());
    }
    const a: number = l.toNumber();
    const b: number = r.toNumber();
    if (op === '+') { return CValue.fromNum(a + b); }
    if (op === '-') { return CValue.fromNum(a - b); }
    if (op === '*') { return CValue.fromNum(a * b); }
    if (op === '/') { return CValue.fromNum(b === 0 ? 0 : a / b); }
    if (op === '%') { return CValue.fromNum(b === 0 ? 0 : a % b); }
    if (op === '==') { return CValue.fromNum(a === b ? 1 : 0); }
    if (op === '!=') { return CValue.fromNum(a !== b ? 1 : 0); }
    if (op === '<') { return CValue.fromNum(a < b ? 1 : 0); }
    if (op === '>') { return CValue.fromNum(a > b ? 1 : 0); }
    if (op === '<=') { return CValue.fromNum(a <= b ? 1 : 0); }
    if (op === '>=') { return CValue.fromNum(a >= b ? 1 : 0); }
    if (op === '&') { return CValue.fromNum(Math.floor(a) & Math.floor(b)); }
    if (op === '|') { return CValue.fromNum(Math.floor(a) | Math.floor(b)); }
    if (op === '^') { return CValue.fromNum(Math.floor(a) ^ Math.floor(b)); }
    if (op === '<<') { return CValue.fromNum(Math.floor(a) << Math.floor(b)); }
    if (op === '>>') { return CValue.fromNum(Math.floor(a) >> Math.floor(b)); }
    return CValue.fromNum(0);
  }

  private assignTo(target: CExpr | null, val: CValue, env: CEnv): void {
    if (target === null) {
      return;
    }
    if (target.kind === 'var') {
      env.set(target.s, val);
      return;
    }
    if (target.kind === 'index') {
      const arr: CValue = env.get(target.s);
      const idx: number = Math.floor(target.left !== null ? this.eval(target.left, env).toNumber() : 0);
      if (arr.kind === CValue.ARR && idx >= 0 && idx < arr.arr.length) {
        arr.arr[idx] = val.toNumber();
      }
      return;
    }
    if (target.kind === 'unary' && target.s === '*') {
      // 简化指针解引用：*p = v，p 存的是变量名字符串
      const p: CValue = target.left !== null ? this.eval(target.left, env) : CValue.fromNum(0);
      env.set(p.display(), val);
    }
  }

  private evalCall(e: CExpr, env: CEnv): CValue {
    const name: string = e.s;
    if (name === 'printf' || name === 'puts' || name === 'print') {
      return this.builtinPrint(e, env, name);
    }
    if (name === 'scanf') {
      return this.builtinScanf(e, env);
    }
    if (name === 'getchar') {
      const ch: string = this.readInputChar();
      return ch.length > 0 ? CValue.fromNum(ch.charCodeAt(0)) : CValue.fromNum(-1);
    }
    if (name === 'abs') {
      const v: number = e.args.length > 0 ? this.eval(e.args[0], env).toNumber() : 0;
      return CValue.fromNum(Math.abs(v));
    }
    if (name === 'strlen') {
      const v: CValue = e.args.length > 0 ? this.eval(e.args[0], env) : CValue.fromStr('');
      return CValue.fromNum(v.display().length);
    }
    if (name === 'pow') {
      const a: number = e.args.length > 0 ? this.eval(e.args[0], env).toNumber() : 0;
      const b: number = e.args.length > 1 ? this.eval(e.args[1], env).toNumber() : 0;
      return CValue.fromNum(Math.pow(a, b));
    }
    if (name === 'sqrt') {
      const a: number = e.args.length > 0 ? this.eval(e.args[0], env).toNumber() : 0;
      return CValue.fromNum(Math.sqrt(a));
    }
    if (name === 'max') {
      let m: number = -Infinity;
      for (let i: number = 0; i < e.args.length; i++) {
        m = Math.max(m, this.eval(e.args[i], env).toNumber());
      }
      return CValue.fromNum(m);
    }
    if (name === 'min') {
      let m: number = Infinity;
      for (let i: number = 0; i < e.args.length; i++) {
        m = Math.min(m, this.eval(e.args[i], env).toNumber());
      }
      return CValue.fromNum(m);
    }
    const fn: CStmt | undefined = this.funcs.get(name);
    if (fn === undefined) {
      throw new Error('未定义的函数: ' + name + '()');
    }
    this.callDepth++;
    if (this.callDepth > 100) {
      throw new Error('函数调用层数超限（可能无限递归），已强制停止');
    }
    const callEnv: CEnv = new CEnv(this.env);
    for (let i: number = 0; i < fn.params.length && i < e.args.length; i++) {
      callEnv.define(fn.params[i], this.eval(e.args[i], env));
    }
    const saved: CEnv = this.env;
    this.env = callEnv;
    const flow: CFlow = this.execList(fn.body, callEnv);
    this.env = saved;
    this.callDepth--;
    return flow.value;
  }

  /**
   * scanf 简化实现：支持 %d %i %u %x %o %f %lf %g %s %c %%，支持 &变量 取地址、%*d 抑制赋值、
   * 格式串中的普通字符与空白。返回值 = 成功赋值个数（遇 EOF 提前返回 -1），与 C 语义一致。
   */
  private builtinScanf(e: CExpr, env: CEnv): CValue {
    if (e.args.length === 0) {
      return CValue.fromNum(0);
    }
    const fmtVal: CValue = this.eval(e.args[0], env);
    const fmt: string = fmtVal.kind === CValue.STR ? fmtVal.str : fmtVal.display();
    let argIdx: number = 1;
    let i: number = 0;
    let assigned: number = 0;
    while (i < fmt.length) {
      const c: string = fmt.charAt(i);
      if (c !== '%') {
        // 格式串中的空白：吃掉输入中的任意空白；普通字符：要求严格匹配
        if (c === ' ' || c === '\t' || c === '\n' || c === '\r') {
          this.skipInputSpace();
        } else {
          if (this.inputEOF() || this.inputBuf.charAt(this.inputPos) !== c) {
            return CValue.fromNum(assigned > 0 ? assigned : -1);
          }
          this.inputPos++;
        }
        i++;
        continue;
      }
      i++;
      if (i >= fmt.length) {
        break;
      }
      if (fmt.charAt(i) === '%') {
        // %% 期待输入一个字面 %
        if (this.inputEOF() || this.inputBuf.charAt(this.inputPos) !== '%') {
          return CValue.fromNum(assigned > 0 ? assigned : -1);
        }
        this.inputPos++;
        i++;
        continue;
      }
      // 抑制赋值标记 *
      let suppress: boolean = false;
      if (fmt.charAt(i) === '*') {
        suppress = true;
        i++;
      }
      // 宽度（简化：按宽度限制读取字符数）
      let widthText: string = '';
      while (i < fmt.length && fmt.charAt(i) >= '0' && fmt.charAt(i) <= '9') {
        widthText += fmt.charAt(i);
        i++;
      }
      const width: number = widthText.length > 0 ? Number(widthText) : 0;
      // 长度修饰符 l / ll / h / hh
      while (i < fmt.length && (fmt.charAt(i) === 'l' || fmt.charAt(i) === 'h')) {
        i++;
      }
      if (i >= fmt.length) {
        break;
      }
      const conv: string = fmt.charAt(i);
      i++;
      let val: CValue | null = null;
      if (conv === 'd' || conv === 'i' || conv === 'u' || conv === 'o' || conv === 'x' || conv === 'X') {
        let raw: string = this.readInputNumber();
        if (width > 0 && raw.length > width) {
          raw = raw.substring(0, width);
        }
        if (raw.length === 0) {
          return CValue.fromNum(assigned > 0 ? assigned : -1);
        }
        let base: number = 10;
        if (conv === 'o') { base = 8; }
        if (conv === 'x' || conv === 'X') { base = 16; }
        let num: number = base === 10 ? Number(raw) : parseInt(raw, base);
        if (isNaN(num)) {
          return CValue.fromNum(assigned > 0 ? assigned : -1);
        }
        val = CValue.fromNum(Math.floor(num));
      } else if (conv === 'f' || conv === 'F' || conv === 'g' || conv === 'G' || conv === 'e' || conv === 'E') {
        let raw: string = this.readInputNumber();
        if (width > 0 && raw.length > width) {
          raw = raw.substring(0, width);
        }
        if (raw.length === 0) {
          return CValue.fromNum(assigned > 0 ? assigned : -1);
        }
        const num: number = Number(raw);
        if (isNaN(num)) {
          return CValue.fromNum(assigned > 0 ? assigned : -1);
        }
        val = CValue.fromNum(num);
      } else if (conv === 's') {
        let raw: string = this.readInputWord();
        if (width > 0 && raw.length > width) {
          const consume: number = raw.length - width;
          this.inputPos -= consume;
          raw = raw.substring(0, width);
        }
        if (raw.length === 0) {
          return CValue.fromNum(assigned > 0 ? assigned : -1);
        }
        val = CValue.fromStr(raw);
      } else if (conv === 'c') {
        const raw: string = this.readInputChar();
        if (raw.length === 0) {
          return CValue.fromNum(assigned > 0 ? assigned : -1);
        }
        val = CValue.fromNum(raw.charCodeAt(0));
      } else {
        // 未知转换：跳过一个词，避免卡死
        this.readInputWord();
        continue;
      }
      // 取目标参数并写回（&变量 -> unary 节点；也允许直接传变量名）
      // 注意：%*d 抑制赋值时不消耗参数槽位
      let target: CExpr | null = null;
      if (!suppress && argIdx < e.args.length) {
        target = e.args[argIdx];
        argIdx++;
      }
      if (!suppress && target !== null && val !== null) {
        let writeTo: CExpr | null = target;
        if (target.kind === 'unary' && target.s === '&') {
          writeTo = target.left;
        }
        if (writeTo !== null && (writeTo.kind === 'var' || writeTo.kind === 'index')) {
          this.assignTo(writeTo, val, env);
        }
        assigned++;
      }
    }
    return CValue.fromNum(assigned);
  }

  private builtinPrint(e: CExpr, env: CEnv, name: string): CValue {
    if (e.args.length === 0) {
      return CValue.fromNum(0);
    }
    if (name === 'print') {
      let s: string = '';
      for (let i: number = 0; i < e.args.length; i++) {
        s += this.eval(e.args[i], env).display();
      }
      this.output += s;
      return CValue.fromNum(s.length);
    }
    if (name === 'puts') {
      const v: CValue = this.eval(e.args[0], env);
      this.output += v.display() + '\n';
      return CValue.fromNum(0);
    }
    // printf 格式化
    const fmtVal: CValue = this.eval(e.args[0], env);
    const fmt: string = fmtVal.kind === CValue.STR ? fmtVal.str : fmtVal.display();
    let argIdx: number = 1;
    let i: number = 0;
    while (i < fmt.length) {
      const c: string = fmt.charAt(i);
      if (c !== '%') {
        this.output += c;
        i++;
        continue;
      }
      i++;
      if (i >= fmt.length) {
        break;
      }
      if (fmt.charAt(i) === '%') {
        this.output += '%';
        i++;
        continue;
      }
      // 解析标志与宽度: %-5d %.2f %02d %+d
      let spec: string = '';
      while (i < fmt.length && '+- 0.#'.indexOf(fmt.charAt(i)) >= 0) {
        spec += fmt.charAt(i);
        i++;
      }
      while (i < fmt.length && fmt.charAt(i) >= '0' && fmt.charAt(i) <= '9') {
        spec += fmt.charAt(i);
        i++;
      }
      if (i < fmt.length && fmt.charAt(i) === '.') {
        spec += fmt.charAt(i);
        i++;
        while (i < fmt.length && fmt.charAt(i) >= '0' && fmt.charAt(i) <= '9') {
          spec += fmt.charAt(i);
          i++;
        }
      }
      // 长度修饰符 l/ll/h
      while (i < fmt.length && ('l' === fmt.charAt(i) || 'h' === fmt.charAt(i))) {
        i++;
      }
      if (i >= fmt.length) {
        break;
      }
      const conv: string = fmt.charAt(i);
      i++;
      let text: string = '';
      if (conv === 'd' || conv === 'i' || conv === 'u' || conv === 'x' || conv === 'X' || conv === 'o' || conv === 'c') {
        const v: CValue = argIdx < e.args.length ? this.eval(e.args[argIdx], env) : CValue.fromNum(0);
        argIdx++;
        let num: number = v.toNumber();
        // C 整数转换向零截断（JS 的 Math.floor 对负数是向下取整，不符 C 语义）
        let trunc: number = num < 0 ? Math.ceil(num) : Math.floor(num);
        if (conv === 'c') {
          text = String.fromCharCode(trunc);
        } else if (conv === 'x') {
          text = trunc.toString(16);
        } else if (conv === 'X') {
          text = trunc.toString(16).toUpperCase();
        } else if (conv === 'o') {
          text = trunc.toString(8);
        } else {
          text = trunc.toFixed(0);
        }
      } else if (conv === 'f' || conv === 'F' || conv === 'g' || conv === 'G' || conv === 'e' || conv === 'E') {
        const v: CValue = argIdx < e.args.length ? this.eval(e.args[argIdx], env) : CValue.fromNum(0);
        argIdx++;
        let prec: number = 6;
        const dot: number = spec.indexOf('.');
        if (dot >= 0) {
          const ps: string = spec.substring(dot + 1);
          const pn: number = Number(ps);
          if (!isNaN(pn)) {
            prec = pn;
          }
        }
        if (conv === 'g' || conv === 'G') {
          text = v.toNumber().toString();
        } else if (conv === 'e' || conv === 'E') {
          text = v.toNumber().toExponential(prec);
        } else {
          text = v.toNumber().toFixed(prec);
        }
      } else if (conv === 's') {
        const v: CValue = argIdx < e.args.length ? this.eval(e.args[argIdx], env) : CValue.fromStr('');
        argIdx++;
        text = v.kind === CValue.STR ? v.str : v.display();
      } else if (conv === 'p') {
        const v: CValue = argIdx < e.args.length ? this.eval(e.args[argIdx], env) : CValue.fromNum(0);
        argIdx++;
        text = '0x' + Math.floor(v.toNumber()).toString(16);
      } else {
        text = '%' + conv;
      }
      // 宽度与左对齐
      let width: number = 0;
      const minus: boolean = spec.indexOf('-') >= 0;
      const zero: boolean = spec.indexOf('0') >= 0 && spec.indexOf('.') < 0;
      let ws: string = '';
      let k: number = 0;
      while (k < spec.length && spec.charAt(k) >= '0' && spec.charAt(k) <= '9') {
        ws += spec.charAt(k);
        k++;
      }
      if (ws.length > 0) {
        width = Number(ws);
      }
      if (width > text.length) {
        const pad: string = zero ? '0' : ' ';
        let padStr: string = '';
        for (let p: number = 0; p < width - text.length; p++) {
          padStr += pad;
        }
        text = minus ? text + padStr : padStr + text;
      }
      this.output += text;
    }
    return CValue.fromNum(argIdx - 1);
  }
}
